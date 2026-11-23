# Inspect in-cell Excel images through OOXML metadata and relationships.
# Media bytes are extracted only when explicitly requested.

.xlsx_list_parts <- function(file, max_parts = 12000L) {
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !nzchar(file) || !file.exists(file) || dir.exists(file)) {
    abort_quipu("errors.excel_file_not_found")
  }
  if (!is.numeric(max_parts) || length(max_parts) != 1L ||
      !is.finite(max_parts) || max_parts < 1 || max_parts != floor(max_parts)) {
    abort_quipu("errors.excel_invalid_options")
  }

  inventory <- tryCatch(
    suppressWarnings(utils::unzip(file, list = TRUE)),
    error = function(error) abort_quipu("errors.excel_invalid_archive")
  )
  if (!is.data.frame(inventory) ||
      !all(c("Name", "Length") %in% names(inventory)) ||
      nrow(inventory) == 0L || nrow(inventory) > max_parts) {
    abort_quipu("errors.excel_invalid_archive")
  }

  paths <- inventory$Name
  lengths <- as.double(inventory$Length)
  unsafe <- is.na(paths) | !nzchar(paths) |
    grepl("(^/|\\\\|(^|/)\\.\\.?(/|$)|[[:cntrl:]]|^[A-Za-z]:)", paths,
          perl = TRUE)
  if (any(unsafe) || anyDuplicated(paths) ||
      any(!is.finite(lengths) | lengths < 0) ||
      sum(lengths) > 512 * 1024^2) {
    abort_quipu("errors.excel_invalid_archive")
  }
  stats::setNames(lengths, paths)
}

.xlsx_read_part <- function(file, inventory, part, max_bytes = 8e6) {
  if (!is.character(part) || length(part) != 1L || is.na(part) ||
      !nzchar(part) || !is.numeric(max_bytes) ||
      length(max_bytes) != 1L || !is.finite(max_bytes) ||
      max_bytes < 1 || max_bytes > .Machine$integer.max - 1) {
    abort_quipu("errors.excel_invalid_options")
  }
  size <- unname(inventory[part])
  if (length(size) != 1L || is.na(size) || !is.finite(size) ||
      size < 1 || size > max_bytes) {
    abort_quipu("errors.excel_part_missing_or_large")
  }

  connection <- tryCatch(
    unz(file, part, open = "rb"),
    error = function(error) abort_quipu("errors.excel_invalid_archive")
  )
  on.exit(close(connection), add = TRUE)
  bytes <- tryCatch(
    suppressWarnings(readBin(connection, what = "raw",
                             n = as.integer(size) + 1L)),
    error = function(error) abort_quipu("errors.excel_part_truncated")
  )
  if (length(bytes) != size) {
    abort_quipu("errors.excel_part_truncated")
  }
  tryCatch(
    xml2::read_xml(bytes, options = "NONET"),
    error = function(error) abort_quipu("errors.excel_invalid_xml")
  )
}

.xlsx_resolve_part_path <- function(source, target) {
  if (!is.character(target) || length(target) != 1L ||
      is.na(target) || !nzchar(target) ||
      grepl("^[A-Za-z][A-Za-z0-9+.-]*:|[?#\\\\%[:cntrl:]]", target,
            perl = TRUE)) {
    return(NA_character_)
  }
  segments <- if (startsWith(target, "/")) {
    character()
  } else {
    strsplit(dirname(source), "/", fixed = TRUE)[[1L]]
  }
  for (segment in strsplit(sub("^/", "", target), "/", fixed = TRUE)[[1L]]) {
    if (segment %in% c("", ".")) {
      next
    }
    if (segment == "..") {
      if (!length(segments)) {
        return(NA_character_)
      }
      segments <- segments[-length(segments)]
    } else {
      segments <- c(segments, segment)
    }
  }
  result <- paste(segments, collapse = "/")
  if (!startsWith(result, "xl/") ||
      grepl("(^|/)\\.\\.?(/|$)", result)) {
    return(NA_character_)
  }
  result
}

.xlsx_attribute <- function(node, attribute) {
  if (inherits(node, "xml_missing")) {
    return(NA_character_)
  }
  attributes <- xml2::xml_attrs(node)
  if (attribute %in% names(attributes)) {
    return(unname(attributes[[attribute]]))
  }
  matches <- which(sub("^.*:", "", names(attributes)) == attribute)
  if (length(matches) == 1L) {
    unname(attributes[[matches]])
  } else {
    NA_character_
  }
}

.xlsx_children <- function(node, tag) {
  xml2::xml_find_all(node, paste0("./*[local-name()='", tag, "']"))
}

.xlsx_descendants <- function(node, tag) {
  xml2::xml_find_all(node, paste0(".//*[local-name()='", tag, "']"))
}

.xlsx_index <- function(value, length, base = 0L) {
  if (length(value) != 1L || is.na(value) ||
      !grepl("^[0-9]+$", as.character(value)) ||
      !is.numeric(length) || length(length) != 1L ||
      is.na(length) || length < 1L) {
    return(NA_integer_)
  }
  index <- suppressWarnings(as.integer(value))
  if (is.na(index) || index < base ||
      as.double(index) - base >= length) {
    return(NA_integer_)
  }
  index - base + 1L
}

.xlsx_relationships <- function(file, inventory, relationships_part, source) {
  if (!(relationships_part %in% names(inventory))) {
    return(character())
  }
  document <- .xlsx_read_part(file, inventory, relationships_part)
  relationships <- .xlsx_descendants(document, "Relationship")
  ids <- vapply(relationships, .xlsx_attribute, character(1), "Id")
  if (anyNA(ids) || any(!nzchar(ids)) || anyDuplicated(ids)) {
    abort_quipu("errors.excel_invalid_relationships")
  }
  targets <- vapply(relationships, function(item) {
    if (identical(.xlsx_attribute(item, "TargetMode"), "External")) {
      return(NA_character_)
    }
    .xlsx_resolve_part_path(source, .xlsx_attribute(item, "Target"))
  }, character(1))
  stats::setNames(targets, ids)
}

.xlsx_sheet_name <- function(file, inventory, sheet) {
  workbook <- .xlsx_read_part(file, inventory, "xl/workbook.xml")
  sheets <- .xlsx_descendants(workbook, "sheet")
  names <- vapply(sheets, .xlsx_attribute, character(1), "name")
  index <- if (is.numeric(sheet)) {
    .xlsx_index(sheet, length(sheets), base = 1L)
  } else {
    match(sheet, names)
  }
  if (length(index) != 1L || is.na(index)) {
    abort_quipu("errors.excel_sheet_not_found")
  }

  relationships <- .xlsx_relationships(
    file, inventory, "xl/_rels/workbook.xml.rels", "xl/workbook.xml"
  )
  relationship_id <- .xlsx_attribute(sheets[[index]], "id")
  path <- unname(relationships[relationship_id])
  if (length(path) != 1L || is.na(path) ||
      !(path %in% names(inventory)) ||
      !grepl("^xl/worksheets/[^/]+\\.xml$", path, ignore.case = TRUE)) {
    abort_quipu("errors.excel_invalid_sheet_relationship")
  }
  list(sheet = names[[index]], path = path)
}

.xlsx_column_index <- function(cell) {
  if (!is.character(cell) || length(cell) != 1L || is.na(cell)) {
    return(NA_integer_)
  }
  letters <- sub("[0-9]+$", "", cell)
  if (!grepl("^[A-Z]{1,3}$", letters)) {
    return(NA_integer_)
  }
  index <- 0L
  for (letter in utf8ToInt(letters)) {
    index <- index * 26L + letter - 64L
  }
  if (index > 16384L) NA_integer_ else index
}

.xlsx_column_letters <- function(index) {
  if (!is.numeric(index) || length(index) != 1L ||
      !is.finite(index) || index < 1L || index > 16384L ||
      index != floor(index)) {
    abort_quipu("errors.excel_invalid_cells")
  }
  letters <- ""
  while (index > 0L) {
    index <- index - 1L
    letters <- paste0(LETTERS[index %% 26L + 1L], letters)
    index <- index %/% 26L
  }
  letters
}

.xlsx_rich_index <- function(file, inventory) {
  if (!("xl/metadata.xml" %in% names(inventory))) {
    return(integer())
  }
  metadata <- .xlsx_read_part(file, inventory, "xl/metadata.xml")
  types <- .xlsx_descendants(metadata, "metadataType")
  type_names <- vapply(types, .xlsx_attribute, character(1), "name")
  future <- .xlsx_descendants(metadata, "futureMetadata")
  future <- future[vapply(future, function(item) {
    identical(.xlsx_attribute(item, "name"), "XLRICHVALUE")
  }, logical(1))]
  if (!length(future)) {
    return(integer())
  }

  rich_blocks <- .xlsx_children(future[[1L]], "bk")
  value_metadata <- .xlsx_descendants(metadata, "valueMetadata")
  if (!length(value_metadata)) {
    return(integer())
  }
  blocks <- .xlsx_children(value_metadata[[1L]], "bk")
  indices <- rep(NA_integer_, length(blocks))
  for (index in seq_along(blocks)) {
    references <- .xlsx_children(blocks[[index]], "rc")
    if (!length(references)) {
      next
    }
    # Metadata types use one-based indexes; rich blocks use zero-based indexes.
    type_index <- .xlsx_index(
      .xlsx_attribute(references[[1L]], "t"), length(type_names), base = 1L
    )
    if (is.na(type_index) || type_names[[type_index]] != "XLRICHVALUE") {
      next
    }
    block_index <- .xlsx_index(
      .xlsx_attribute(references[[1L]], "v"), length(rich_blocks)
    )
    if (is.na(block_index)) {
      next
    }
    value <- .xlsx_descendants(rich_blocks[[block_index]], "rvb")
    if (length(value)) {
      indices[[index]] <- suppressWarnings(
        as.integer(.xlsx_attribute(value[[1L]], "i"))
      )
    }
  }
  indices
}

.xlsx_rich_table <- function(file, inventory) {
  candidates <- grep(
    "^xl/richData/(rd)?richvalue[0-9]*\\.xml$",
    names(inventory), value = TRUE, ignore.case = TRUE
  )
  if (!length(candidates)) {
    return(character())
  }
  values <- .xlsx_descendants(
    .xlsx_read_part(file, inventory, candidates[[1L]]), "rv"
  )
  if (!length(values)) {
    return(character())
  }

  structure_files <- grep(
    "^xl/richData/(rd)?richvalue(s)?structure[0-9]*\\.xml$",
    names(inventory), value = TRUE, ignore.case = TRUE
  )
  structures <- if (length(structure_files)) {
    .xlsx_descendants(
      .xlsx_read_part(file, inventory, structure_files[[1L]]), "s"
    )
  } else {
    list()
  }
  type_files <- grep(
    "^xl/richData/richValueTypes[0-9]*\\.xml$",
    names(inventory), value = TRUE, ignore.case = TRUE
  )
  types <- if (length(type_files)) {
    .xlsx_descendants(
      .xlsx_read_part(file, inventory, type_files[[1L]]), "type"
    )
  } else {
    list()
  }
  relationship_files <- grep(
    "^xl/richData/richValueRel[0-9]*\\.xml$",
    names(inventory), value = TRUE, ignore.case = TRUE
  )
  if (!length(relationship_files)) {
    return(character())
  }
  relationship_file <- relationship_files[[1L]]
  slots <- .xlsx_descendants(
    .xlsx_read_part(file, inventory, relationship_file), "rel"
  )
  relationship_part <- paste0(
    dirname(relationship_file), "/_rels/", basename(relationship_file),
    ".rels"
  )
  relations <- .xlsx_relationships(
    file, inventory, relationship_part, relationship_file
  )
  targets <- vapply(slots, function(item) {
    id <- .xlsx_attribute(item, "id")
    if (is.na(id) || !(id %in% names(relations))) {
      return(NA_character_)
    }
    unname(relations[[id]])
  }, character(1))

  resolved <- rep(NA_character_, length(values))
  for (index in seq_along(values)) {
    item <- values[[index]]
    structure_index <- .xlsx_index(
      .xlsx_attribute(item, "s"), length(structures)
    )
    fields <- .xlsx_children(item, "v")
    if (!is.na(structure_index)) {
      structure <- structures[[structure_index]]
      if (!identical(.xlsx_attribute(structure, "t"), "_localImage")) {
        next
      }
      keys <- .xlsx_children(structure, "k")
      names <- vapply(keys, .xlsx_attribute, character(1), "n")
      position <- which(names == "_rvRel:LocalImageIdentifier")
    } else {
      # Older rich-value records identify image members using a typed rel slot.
      type_code <- .xlsx_attribute(item, "type")
      matches <- which(vapply(types, function(type) {
        identical(.xlsx_attribute(type, "id"), type_code) &&
          identical(.xlsx_attribute(type, "name"),
                    "com.microsoft.excel.image")
      }, logical(1)))
      if (length(matches) != 1L) {
        next
      }
      position <- which(vapply(fields, function(field) {
        identical(.xlsx_attribute(field, "kind"), "rel")
      }, logical(1)))
    }
    if (length(position) != 1L || position > length(fields)) {
      next
    }
    slot_index <- .xlsx_index(xml2::xml_text(fields[[position]]),
                              length(targets))
    if (!is.na(slot_index)) {
      resolved[[index]] <- targets[[slot_index]]
    }
  }
  resolved
}

.xlsx_image_cells <- function(file, inventory, sheet_path) {
  sheet <- .xlsx_read_part(file, inventory, sheet_path, max_bytes = 50e6)
  cells <- .xlsx_descendants(sheet, "c")
  references <- vapply(cells, .xlsx_attribute, character(1), "r")
  columns <- vapply(references, .xlsx_column_index, integer(1))
  rows <- suppressWarnings(as.integer(sub("^[A-Z]+", "", references)))
  valid <- !is.na(columns) & !is.na(rows) &
    rows >= 1L & rows <= 1048576L &
    grepl("^[A-Z]{1,3}[1-9][0-9]*$", references)
  valid[is.na(valid)] <- FALSE
  present_rows <- rows[valid]
  present_columns <- columns[valid]
  first_row <- if (length(present_rows)) min(present_rows) else 1L
  range <- if (length(present_rows)) {
    paste0("A", first_row, ":",
           .xlsx_column_letters(max(present_columns)), max(present_rows))
  } else {
    NULL
  }

  value_metadata <- vapply(cells, .xlsx_attribute, character(1), "vm")
  candidate_indices <- which(valid & !is.na(value_metadata) &
                               nzchar(value_metadata))
  if (anyDuplicated(references[candidate_indices])) {
    abort_quipu("errors.excel_invalid_cells")
  }
  list(
    range = range, first = first_row,
    cells = references[candidate_indices],
    row = rows[candidate_indices],
    column = columns[candidate_indices],
    vm = value_metadata[candidate_indices]
  )
}

.xlsx_extract_media <- function(file, inventory, media, cache_dir,
                                max_bytes = 15e6, workbook_id = NULL) {
  .validate_image_cache(cache_dir)
  if (!is.character(media) || length(media) != 1L || is.na(media) ||
      !grepl("^xl/media/[^/]+\\.(png|jpe?g|webp)$", media,
             ignore.case = TRUE) ||
      !(media %in% names(inventory))) {
    abort_quipu("errors.excel_invalid_image_reference")
  }
  if (!is.numeric(max_bytes) || length(max_bytes) != 1L ||
      is.na(max_bytes) || !is.finite(max_bytes) ||
      max_bytes < 1 || max_bytes > .Machine$integer.max - 1) {
    abort_quipu("errors.excel_invalid_options")
  }
  size <- unname(inventory[[media]])
  if (!is.finite(size) || size < 1 || size > max_bytes) {
    abort_quipu("errors.excel_image_too_large")
  }

  if (is.null(workbook_id)) {
    workbook_id <- tryCatch(unname(tools::md5sum(file)),
                            error = function(error) NA_character_)
  }
  if (!is.character(workbook_id) || length(workbook_id) != 1L ||
      is.na(workbook_id) || !grepl("^[0-9a-f]{32}$", workbook_id)) {
    abort_quipu("errors.excel_invalid_archive")
  }
  extension <- tolower(tools::file_ext(media))
  expected_mime <- switch(
    extension, jpg = "image/jpeg", jpeg = "image/jpeg",
    png = "image/png", webp = "image/webp"
  )
  # The part's exact archive index avoids collisions in sanitized filenames.
  media_index <- match(media, names(inventory))
  destination <- file.path(
    cache_dir, paste0(workbook_id, "_", media_index, ".", extension)
  )

  validate_file <- function(path) {
    actual_size <- file.info(path)$size
    if (length(actual_size) != 1L || is.na(actual_size) ||
        actual_size < 1 || actual_size > max_bytes) {
      abort_quipu("errors.excel_image_too_large")
    }
    mime <- .image_signature_type(path)
    if (!identical(mime, expected_mime)) {
      abort_quipu("errors.excel_image_mime_mismatch")
    }
    dimensions <- .detect_image_dimensions(path, mime)
    tryCatch(
      invisible(magick::image_read(path)),
      error = function(error) abort_quipu("errors.excel_image_corrupted")
    )
    list(mime = mime, width = unname(dimensions[["width"]]),
         height = unname(dimensions[["height"]]))
  }

  symlink <- tryCatch(Sys.readlink(destination),
                      error = function(error) NA_character_)
  if (length(symlink) != 1L || is.na(symlink) || nzchar(symlink)) {
    abort_quipu("errors.excel_cached_image_invalid")
  }
  if (file.exists(destination)) {
    result <- tryCatch(
      validate_file(destination),
      error = function(error) abort_quipu("errors.excel_cached_image_invalid")
    )
  } else {
    connection <- tryCatch(
      unz(file, media, open = "rb"),
      error = function(error) abort_quipu("errors.excel_invalid_archive")
    )
    on.exit(close(connection), add = TRUE)
    bytes <- tryCatch(
      suppressWarnings(readBin(connection, what = "raw",
                               n = as.integer(size) + 1L)),
      error = function(error) abort_quipu("errors.excel_image_truncated")
    )
    if (length(bytes) != size) {
      abort_quipu("errors.excel_image_truncated")
    }

    temporary <- tempfile("quipu_image_", tmpdir = cache_dir,
                          fileext = paste0(".", extension))
    on.exit(unlink(temporary), add = TRUE)
    tryCatch(
      writeBin(bytes, temporary),
      error = function(error) abort_quipu("errors.excel_image_cache_failed")
    )
    result <- validate_file(temporary)
    .validate_image_cache(cache_dir)
    if (!isTRUE(file.rename(temporary, destination))) {
      abort_quipu("errors.excel_image_cache_failed")
    }
  }
  c(result, list(local_path = destination, status = "ok",
                 error = NA_character_, error_key = NA_character_))
}

#' Read images embedded inside Excel cells
#'
#' Follows a cell's `vm` metadata through Excel rich values and OOXML
#' relationships. Media file ordering is never used to infer cell positions.
#' Floating pictures and `IMAGE()` links without local media are not extracted.
#'
#' @param file Path to an existing `.xlsx` or `.xlsm` workbook.
#' @param sheet A 1-based sheet index or exact sheet name.
#' @param extract Whether to extract and validate image bytes.
#' @param cache_dir An image cache returned by [create_image_cache()]. Required
#'   when `extract` is `TRUE`; the caller owns cache cleanup.
#' @param language User-facing language, `"en"` or `"es"`. Error conditions
#'   retain language-independent keys for session-level translation.
#' @return A `data.frame` with one row per indexed image. Columns include
#'   `source`, `sheet`, `cell`, `row`, `column`, `resource_id`, `media_part`,
#'   `mime`, `local_path`, `width`, `height`, `status`, `error`, and `error_key`.
#'   The `excel_range` and `excel_header_row` attributes describe the source
#'   worksheet range used by [read_data()] to align images with rows.
#' @export
read_excel_cell_images <- function(file, sheet = 1, extract = FALSE,
                                   cache_dir = NULL, language = "en") {
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !nzchar(file) || !file.exists(file) || dir.exists(file)) {
    abort_quipu("errors.excel_file_not_found")
  }
  if (!(tolower(tools::file_ext(file)) %in% c("xlsx", "xlsm"))) {
    abort_quipu("errors.excel_invalid_file")
  }
  if ((!is.numeric(sheet) && !is.character(sheet)) ||
      length(sheet) != 1L || is.na(sheet) ||
      (is.character(sheet) && !nzchar(trimws(sheet))) ||
      (is.numeric(sheet) &&
       (!is.finite(sheet) || sheet < 1L || sheet != floor(sheet)))) {
    abort_quipu("errors.excel_sheet_not_found")
  }
  if (!is.logical(extract) || length(extract) != 1L || is.na(extract)) {
    abort_quipu("errors.excel_invalid_options")
  }
  if (!is.character(language) || length(language) != 1L ||
      is.na(language) || !(language %in% c("en", "es"))) {
    abort_quipu("errors.invalid_language")
  }
  if (extract) {
    .validate_image_cache(cache_dir)
  }

  result <- data.frame(
    source = character(), sheet = character(), cell = character(),
    row = integer(), column = integer(), resource_id = character(),
    media_part = character(), mime = character(), local_path = character(),
    width = integer(), height = integer(), status = character(),
    error = character(), error_key = character(), stringsAsFactors = FALSE
  )
  inventory <- .xlsx_list_parts(file)
  selected <- .xlsx_sheet_name(file, inventory, sheet)
  candidates <- .xlsx_image_cells(file, inventory, selected$path)
  metadata_indices <- .xlsx_rich_index(file, inventory)
  rich_values <- .xlsx_rich_table(file, inventory)
  if (!length(candidates$vm) || !length(metadata_indices) ||
      !length(rich_values)) {
    attr(result, "excel_range") <- candidates$range
    attr(result, "excel_header_row") <- candidates$first
    return(result)
  }

  workbook_id <- if (extract) {
    tryCatch(unname(tools::md5sum(file)),
             error = function(error) abort_quipu("errors.excel_invalid_archive"))
  } else {
    NULL
  }
  for (index in seq_along(candidates$vm)) {
    metadata_index <- .xlsx_index(candidates$vm[[index]],
                                  length(metadata_indices), base = 1L)
    if (is.na(metadata_index) || is.na(metadata_indices[[metadata_index]])) {
      next
    }
    rich_index <- .xlsx_index(metadata_indices[[metadata_index]],
                             length(rich_values))
    if (is.na(rich_index)) {
      next
    }
    media <- rich_values[[rich_index]]
    if (is.na(media)) {
      next
    }
    valid_media <- media %in% names(inventory) &&
      grepl("^xl/media/[^/]+\\.(png|jpe?g|webp)$", media,
            ignore.case = TRUE)
    error_key <- if (valid_media) NA_character_ else {
      "errors.excel_invalid_image_reference"
    }
    record <- list(
      source = "excel", sheet = selected$sheet,
      cell = candidates$cells[[index]], row = candidates$row[[index]],
      column = candidates$column[[index]],
      resource_id = paste0(selected$sheet, "!", candidates$cells[[index]]),
      media_part = media, mime = NA_character_, local_path = NA_character_,
      width = NA_integer_, height = NA_integer_,
      status = if (valid_media) "available" else "error",
      error = if (valid_media) NA_character_ else {
        translate_quipu(error_key, language = language)
      },
      error_key = error_key
    )
    if (valid_media && extract) {
      extracted <- tryCatch(
        .xlsx_extract_media(file, inventory, media, cache_dir,
                            workbook_id = workbook_id),
        error = function(error) {
          key <- if (inherits(error, "quipu_condition")) {
            error$key
          } else {
            "errors.excel_image_extract_failed"
          }
          list(status = "error", error_key = key,
               error = translate_quipu(key, language = language))
        }
      )
      record[names(extracted)] <- extracted
    }
    result[nrow(result) + 1L, ] <- record
  }
  attr(result, "excel_range") <- candidates$range
  attr(result, "excel_header_row") <- candidates$first
  result
}
