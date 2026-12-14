// Fathom's string catalogs in i18n/, in the language picked under Setup >
// Region > Language. Omarchy's shell has Commons.Translations since 4.5.0:
// FieldView loads this file through a Loader, so on an older shell it fails
// alone and the field opens in English.

import QtQuick
import qs.Commons as Commons // qmllint disable import

Commons.Translations {
  directory: Qt.resolvedUrl("../i18n")
}
