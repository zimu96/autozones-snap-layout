// Texts shown by the script itself: English, or Italian on an Italian system.
export function tr(english, italian) {
  return String(Qt.locale().uiLanguages[0]).startsWith("it") ? italian : english;
}
