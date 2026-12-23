import XCTest
@testable import CHUCSchedule

final class ScheduleParserTests: XCTestCase {
    private let portalURL = "https://www.chuc.ru/newlk/schedule/"

    func testParsesExactCHUCTableColumnsAndWeekdays() {
        // Anonymized fixture following the real CHUC table structure.
        let source = """
        __CHUC_SCHEDULE_TABLE__
        ИС-1-25
        Время\tДисциплина\tТип\tПреподавательПрепод.\tАудиторияАуд.
        21.12.2026 · Понедельник
        11:30\tОсновы философии\tКонсультация\tПреподаватель А.А.\t407
        13:10\tМатематика\tЭкзамен\tПреподаватель Б.Б.\t502
        22.12.2026 · Вторник
        15:00\tИстория\tПрактика\tПреподаватель В.В.\tСпортзал
        23.12.2026 · Среда
        Занятий нет
        """

        let snapshot = ScheduleParser.parse(source, sourceURL: portalURL)

        XCTAssertEqual(snapshot.groupName, "ИС-1-25")
        XCTAssertEqual(snapshot.lessons.count, 3)

        let monday = snapshot.lessons.filter { $0.dateKey == "2026-12-21" }
        XCTAssertEqual(monday.count, 2)
        XCTAssertEqual(monday[0].startTime, "11:30")
        XCTAssertEqual(monday[0].subject, "Основы философии")
        XCTAssertEqual(monday[0].lessonType, "Консультация")
        XCTAssertEqual(monday[0].teacher, "Преподаватель А.А.")
        XCTAssertEqual(monday[0].room, "407")

        let tuesday = snapshot.lessons.first { $0.dateKey == "2026-12-22" }
        XCTAssertEqual(tuesday?.subject, "История")
        XCTAssertEqual(tuesday?.room, "Спортзал")

        XCTAssertFalse(snapshot.lessons.contains { $0.dateKey == "2026-12-23" })
    }

    func testParsesRoomAsPlainTextAndDoesNotNeedAnchorURL() {
        let source = """
        ИС-1-25
        Время\tДисциплина\tТип\tПреподаватель\tАудитория
        21.12.2026 · Понедельник
        15:00\tФизическая культура\tПрактика\tПреподаватель А.А.\tСпортзал
        """

        let snapshot = ScheduleParser.parse(source, sourceURL: portalURL)

        XCTAssertEqual(snapshot.lessons.first?.room, "Спортзал")
    }

    func testNinetyMinuteDefaultCalculatesEndTime() {
        let lesson = ScheduleLesson(
            dateKey: "2026-12-23",
            startTime: "11:30",
            endTime: nil,
            subject: "Основы философии",
            room: "407",
            teacher: "Преподаватель А.А.",
            lessonType: "Консультация"
        )

        XCTAssertEqual(lesson.endMinutes(defaultDuration: 90), 13 * 60)
        XCTAssertEqual(lesson.displayInterval(defaultDuration: 90), "11:30–13:00")
    }

    func testExplicitEndTimeOverridesDefaultDuration() {
        let lesson = ScheduleLesson(
            dateKey: "2026-12-23",
            startTime: "11:30",
            endTime: "12:45",
            subject: "Тест",
            room: "407",
            teacher: "Преподаватель",
            lessonType: "Практика"
        )

        XCTAssertEqual(lesson.endMinutes(defaultDuration: 90), 12 * 60 + 45)
        XCTAssertEqual(lesson.displayInterval(defaultDuration: 90), "11:30–12:45")
    }

    func testEmptyScheduleDoesNotInventLessons() {
        let snapshot = ScheduleParser.parse(
            "ИС-1-25\nВремя\tДисциплина\tТип\tПреподаватель\tАудитория\n21.12.2026 · Понедельник\nЗанятий нет",
            sourceURL: portalURL
        )

        XCTAssertTrue(snapshot.lessons.isEmpty)
        XCTAssertEqual(snapshot.groupName, "ИС-1-25")
    }
}
