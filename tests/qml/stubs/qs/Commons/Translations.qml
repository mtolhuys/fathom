import QtQuick

QtObject {
  property var directory: ""
  property string language: "en"
  property var strings: ({})

  function t(key, fallback) {
    var value = strings ? strings[key] : undefined
    if (value && typeof value === "object") value = value.other
    if (typeof value === "string" && value.length > 0) return value
    return fallback !== undefined ? fallback : key
  }

  function tn(key, count, fallback) {
    var value = strings ? strings[key] : undefined
    if (typeof value === "string" && value.length > 0) return value
    if (value && typeof value === "object") {
      var form = Number(count) === 1 ? value.one : value.other
      if (typeof form === "string" && form.length > 0) return form
      if (typeof value.other === "string" && value.other.length > 0) return value.other
    }
    return fallback !== undefined ? fallback : key
  }
}
