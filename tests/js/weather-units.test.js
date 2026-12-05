// Omarchy 4.6.0's weather unit fixes, ported to the Aranea fork: units follow
// the pinned place's own country code (from weather.json, the geocoder and
// geo.omarchy.org), so a wttr.in failure cannot flip a foreign place to US
// units; the locale comes from LC_ALL, then LC_MEASUREMENT, then LANG.
const assert = require("node:assert/strict")
const path = require("node:path")
const { test } = require("node:test")

const model = require(path.join(__dirname, "..", "..", "plugins/araneadev.weather/Model.js"))

test("the location file carries an ISO country code, and nothing else", () => {
  const parsed = model.parseLocationFile(
    '{"name":"Leiden","latitude":52.16,"longitude":4.49,"country":"nl"}'
  )
  assert.equal(parsed.country, "NL")
  assert.equal(model.parseLocationFile('{"name":"Leiden","country":"Netherlands"}').country, "")
  assert.equal(model.parseLocationFile("").country, "")
  assert.equal(model.parseLocationFile("not json").country, "")
})

test("geocoder suggestions and commits carry the country code", () => {
  const raw = JSON.stringify({
    results: [
      {
        name: "Paris",
        admin1: "Texas",
        country: "United States",
        country_code: "US",
        latitude: 33.66,
        longitude: -95.56
      }
    ]
  })
  const suggestions = model.parseGeocodingResults(raw)
  assert.equal(suggestions[0].country, "US")
  assert.equal(model.locationCommit("Paris", suggestions, 0).country, "US")
  assert.equal(model.locationCommit("Nowhere", [], 0).country, "")
  assert.equal(model.locationCommit("", [], 0).country, "")
})

test("country codes and locales of the imperial countries pick imperial", () => {
  assert.equal(model.countryUsesImperial("LR"), true)
  assert.equal(model.countryUsesImperial("MM"), true)
  assert.equal(model.countryUsesImperial("NL"), false)
  assert.equal(model.localeUsesImperial("es_US.UTF-8"), true)
  assert.equal(model.localeUsesImperial("my_MM"), true)
  assert.equal(model.localeUsesImperial("en_GB.UTF-8"), false)
  // A US place's own code wins over a metric locale, and a foreign place's
  // over a US locale.
  assert.equal(model.shouldUseImperial("", "nl_NL.UTF-8", "US"), true)
  assert.equal(model.shouldUseImperial("", "en_US.UTF-8", "NL"), false)
})

test("the measurement locale is LC_ALL, then LC_MEASUREMENT, then the fallback", () => {
  assert.equal(model.measurementLocale("de_DE.UTF-8", "en_US.UTF-8", "nl_NL"), "de_DE.UTF-8")
  assert.equal(model.measurementLocale("", " en_US.UTF-8 ", "nl_NL"), "en_US.UTF-8")
  assert.equal(model.measurementLocale(undefined, undefined, "nl_NL"), "nl_NL")
})

const logic = require(path.join(__dirname, "..", "..", "plugins/araneadev.weather/WeatherLogic.js"))

test("a save passes the place's country to omarchy-weather-location", () => {
  assert.deepEqual(logic.locationSaveCommand("Paris", 33.66, -95.56, "US"), [
    "omarchy-weather-location",
    "--set",
    "Paris",
    "33.66,-95.56",
    "--country",
    "US"
  ])
  assert.deepEqual(logic.locationSaveCommand("Leiden", null, null, "NL"), [
    "omarchy-weather-location",
    "--set",
    "Leiden",
    "--country",
    "NL"
  ])
  assert.deepEqual(logic.locationSaveCommand("Leiden", null, null, ""), [
    "omarchy-weather-location",
    "--set",
    "Leiden"
  ])
  assert.deepEqual(logic.locationSaveCommand("", null, null, "NL"), [
    "omarchy-weather-location",
    "--clear"
  ])
})

test("wttr.in's area only counts for the location it was fetched for", () => {
  const report = { nearest_area: [{ country: [{ value: "United States of America" }] }] }
  assert.equal(logic.reportArea(report, "Paris", "Paris"), report.nearest_area[0])
  assert.equal(logic.reportArea(report, "Paris", "Leiden"), null)
  assert.equal(logic.reportArea(null, "Paris", "Paris"), null)
  assert.equal(logic.reportArea({}, "Paris", "Paris"), null)
})
