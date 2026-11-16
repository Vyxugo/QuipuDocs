# Fase 6 · Entrega 5 — Parche de alineación en Certificate

**Origen:** `quipu_fase6_entrega5.zip`.

Se elimina un desplazamiento vertical aplicado al grupo de botones del editor de certificados. Los elementos **Text**, **Image**, **QR**, **Duplicate**, **Delete**, **Edit**, **Preview**, **Save design** y **Export** permanecen en la cabecera de **Quipu Studio** y no se dibujan encima de la barra inferior de formato. La barra de formato queda debajo y conserva sus opciones.

Solo se añade una regla CSS específica de modo Certificate y una prueba estática de regresión. **No** se modifican funciones R, identificadores Shiny, lógica de documentos, enlaces ni `docs/`.

Verificación: abrir `Template & Generate` > `Certificate`, probar los botones con y sin selección de texto; alternar Word/Certificate y cambiar el tamaño del navegador.
