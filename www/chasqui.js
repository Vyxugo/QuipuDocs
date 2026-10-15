//  Chasqui
//  open https://github.com/Vyxugo/chasqui
//  authors .:  Victor-Hugo Baldera Chapoñan and Flavio Lozano-Isla 
//  date .: 2026-10-15

// click on the image preview: moves the selected text
$(document).on('click', '#vista img', function(e) {
  var r = this.getBoundingClientRect();
  Shiny.setInputValue('clic_pct', {x:(e.clientX-r.left)/r.width*100, y:(e.clientY-r.top)/r.height*100, t:Date.now()}, {priority:'event'});
});
// native color picker
$(document).on('input change', '#el_color', function() { Shiny.setInputValue('el_color', this.value); });
Shiny.addCustomMessageHandler('setColor', function(c) { $('#el_color').val(c); Shiny.setInputValue('el_color', c); });

// Chasqui end code
