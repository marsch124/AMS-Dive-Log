import XCTest
@testable import DiveCore

final class Imports010Tests: XCTestCase {
    // MARK: weather (saved small sample, no network)

    private let archive = Data("""
    {"latitude":59.3,"longitude":18.0,"timezone":"Europe/Stockholm","hourly":{"time":["2025-08-12T00:00","2025-08-12T01:00","2025-08-12T02:00","2025-08-12T03:00","2025-08-12T04:00","2025-08-12T05:00","2025-08-12T06:00","2025-08-12T07:00","2025-08-12T08:00","2025-08-12T09:00","2025-08-12T10:00","2025-08-12T11:00","2025-08-12T12:00"],
    "temperature_2m":[12,12,12,12,12,12,13,14,15,16.34,17,18,19.5],"weather_code":[0,0,0,0,0,0,1,1,2,2,3,3,61],"wind_speed_10m":[1,1,1,1,1,1,2,2,3,3.6,4,4,5]}}
    """.utf8)

    func testArchiveAnswerIsReadAtTheHourOfTimeInOrMidday() throws {
        let nine = try XCTUnwrap(WeatherRules.parseArchive(archive, timeIn: "09:40"))
        XCTAssertEqual(nine.airTemp, 16.3); XCTAssertEqual(nine.weatherCode, 2); XCTAssertEqual(nine.wind, 3.6)
        XCTAssertEqual(WeatherRules.weatherLine(code: nine.weatherCode, wind: nine.wind), "Partly cloudy, wind 4 m/s")
        XCTAssertEqual(try XCTUnwrap(WeatherRules.parseArchive(archive, timeIn: "")).airTemp, 19.5)
        XCTAssertNil(WeatherRules.parseArchive(Data("{\"error\":true,\"reason\":\"x\"}".utf8), timeIn: ""))
    }

    func testSeaTemperatureNilWhenServiceHasNoValue() {
        let json = Data(#"{"hourly":{"time":["2025-08-12T09:00","2025-08-12T10:00"],"sea_surface_temperature":[17.26,null]}}"#.utf8)
        XCTAssertEqual(WeatherRules.parseSea(json, timeIn: "09:00"), 17.3)
        XCTAssertNil(WeatherRules.parseSea(json, timeIn: "10:15"))
    }

    func testFillOnlyEmptyFieldsAndEditsDropTheMark() {
        var d = Dive(); d.day = "2025-08-12"; d.airTemp = 20   // typed
        let f = WeatherFacts(airTemp: 16.3, weatherCode: 2, wind: 3.6, seaTemp: 17.3)
        let done = WeatherRules.fill(f, into: &d, freshWater: false)
        XCTAssertEqual(done, ["waterTemp", "weather"]); XCTAssertEqual(d.airTemp, 20); XCTAssertEqual(d.waterTemp, 17.3)
        XCTAssertEqual(d.fetched, ["waterTemp", "weather"])
        var edited = d; edited.waterTemp = 15
        XCTAssertEqual(WeatherRules.stillFetched(d.fetched, old: d, new: edited), ["weather"])
        var lake = Dive(); WeatherRules.fill(f, into: &lake, freshWater: true)
        XCTAssertNil(lake.waterTemp)
    }

    func testOnlyFullDaysWithAPositionAreAsked() {
        var s = Site(); s.latitude = 59.3; s.longitude = 18.0
        var d = Dive(); d.day = "2025-08"
        XCTAssertFalse(WeatherRules.canAsk(d, site: s))
        d.day = "2025-08-12"; XCTAssertTrue(WeatherRules.canAsk(d, site: s)); XCTAssertTrue(WeatherRules.needsFill(d, site: s))
        s.kinds = ["lake"]; d.airTemp = 10; XCTAssertFalse(WeatherRules.needsFill(d, site: s))
        s.latitude = nil; XCTAssertFalse(WeatherRules.canAsk(d, site: s))
    }

    // MARK: Shearwater (invented files)

    func testShearwaterCSVWithTwoMetadataLinesImperial() throws {
        let csv = """
        Dive Number,GF Minimum,Product,Imperial Units,Start Date
        12,30,Teric,True,8/15/2025 4:57:48 PM
        Time (sec),Depth,Average PPO2,Fraction O2,Fraction He,Water Temp,Time To Surface (min),Gas Switch Needed,External PPO2
        0,0,0.99,0.21,0.0,77,0,False,True
        10,33,0.99,0.21,0.0,77,0,False,True
        20,66,0.99,0.21,0.0,68,0,False,True
        30,0,0.99,0.21,0.0,68,0,False,True
        """
        let d = try XCTUnwrap(ComputerFile.parse(Data(csv.utf8), fileName: "x.csv").first)
        XCTAssertEqual(d.day, "2025-08-15"); XCTAssertEqual(d.time, "16:57"); XCTAssertEqual(d.diveNumber, "12")
        XCTAssertEqual(d.maxDepth, 20.1); XCTAssertEqual(d.temperature, 20.0); XCTAssertEqual(d.samples.count, 4)
        XCTAssertFalse(d.dateGuessed)   // 8/15: second number over 12, so not a guess
    }

    func testShearwaterDates() {
        XCTAssertEqual(ShearwaterDate.parse("15/8/2024 16:57:48")?.day, "2024-08-15")
        let g = ShearwaterDate.parse("12/7/2025 8:39:59 PM")
        XCTAssertEqual(g?.day, "2025-12-07"); XCTAssertEqual(g?.time, "20:39"); XCTAssertEqual(g?.guessed, true)
        XCTAssertEqual(ShearwaterDate.parse("Sun Dec 07 20:39:59 CET 2025")?.day, "2025-12-07")
        XCTAssertEqual(ShearwaterDate.parse("2025-12-07 12:05:00")?.time, "12:05")
    }

    func testShearwaterXMLMetricInMillisecondsAndWrongEncodingDeclaration() throws {
        let xml = """
        <?xml version="1.0" encoding="utf-16"?>
        <dive><diveLog><number>7</number><startDate>15/8/2024 16:57:48</startDate><imperialUnits>false</imperialUnits>
        <maxTime>2</maxTime><maxDepth>18.5</maxDepth><diveLogRecords>
        <diveLogRecord><currentTime>0</currentTime><currentDepth>0</currentDepth><waterTemp>14</waterTemp></diveLogRecord>
        <diveLogRecord><currentTime>10000</currentTime><currentDepth>12</currentDepth><waterTemp>12</waterTemp></diveLogRecord>
        <diveLogRecord><currentTime>120000</currentTime><currentDepth>18.5</currentDepth><waterTemp>11</waterTemp></diveLogRecord>
        </diveLogRecords></diveLog></dive>
        """
        let d = try XCTUnwrap(ComputerFile.parse(Data(xml.utf8)).first)
        XCTAssertEqual(d.day, "2024-08-15"); XCTAssertEqual(d.time, "16:57"); XCTAssertEqual(d.maxDepth, 18.5)
        XCTAssertEqual(d.minutes, 2); XCTAssertEqual(d.temperature, 11); XCTAssertEqual(d.samples.last?.seconds, 120)
    }

    func testShearwaterUDDFAndUnreadableFiles() {
        let uddf = """
        <uddf version="3.2.0"><profiledata><repetitiongroup><dive>
        <informationbeforedive><datetime>2025-08-12T09:14:00+02:00</datetime></informationbeforedive>
        <samples><waypoint><depth>5</depth><divetime>60</divetime></waypoint><waypoint><depth>20</depth><divetime>600</divetime></waypoint></samples>
        <informationafterdive><greatestdepth>20</greatestdepth><lowesttemperature>285.15</lowesttemperature></informationafterdive>
        </dive></repetitiongroup></profiledata></uddf>
        """
        let d = ComputerFile.parse(Data(uddf.utf8)).first
        XCTAssertEqual(d?.maxDepth, 20); XCTAssertEqual(d?.temperature, 12)
        XCTAssertTrue(ComputerFile.parse(Data("SQLite format 3\0abc".utf8)).isEmpty)
        XCTAssertTrue(ComputerFile.parse(Data("hello world".utf8)).isEmpty)
    }
}
