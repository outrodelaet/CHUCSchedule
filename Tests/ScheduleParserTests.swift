import XCTest
@testable import CHUCSchedule

final class ScheduleParserTests: XCTestCase {
    func testParsesPortalTableRowsAndGroup() {
        let source = """
        ИС-1-25
        Выбранная неделя
        21.12 — 27.12.2026
        Время\tДисциплина\tТип\tПреподаватель\tАудитория
        21.12.2026 - Понедельник
        11:30\tОсновы философии\tКонсультация\tРовенских Н.В.\t407
        13:10\tЭлементы высшей математики\tЭкзамен\tОвчинникова А.С.\t502
        22.12.2026 - Вторник
        15:00\tИстория\tПрактика\tБустубаева Н.Н.\t309
        """

        let snapshot = ScheduleParser.parse(
            source,
            sourceURL: "https://www.chuc.ru/newlk/schedule/"
        )

        XCTAssertEqual(snapshot.groupName, "ИС-1-25")
        XCTAssertEqual(snapshot.lessons.count, 3)

        let monday = snapshot.lessons.filter { $0.dateKey == "2026-12-21" }
        XCTAssertEqual(monday.count, 2)
        XCTAssertEqual(monday[0].startTime, "11:30")
        XCTAssertEqual(monday[0].subject, "Основы философии")
        XCTAssertEqual(monday[0].lessonType, "Консультация")
        XCTAssertEqual(monday[0].teacher, "Ровенских Н.В.")
        XCTAssertEqual(monday[0].room, "407")

        let tuesday = snapshot.lessons.first { $0.dateKey == "2026-12-22" }
        XCTAssertEqual(tuesday?.subject, "История")
        XCTAssertEqual(tuesday?.room, "309")
    }

    func testNinetyMinuteDefaultCalculatesEndTime() {
        let lesson = ScheduleLesson(
            dateKey: "2026-12-23",
            startTime: "11:30",
            endTime: nil,
            subject: "Основы философии",
            room: "407",
            teacher: "Ровенских Н.В.",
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
            "ИС-1-25\n21.12.2026 - Понедельник\nЗанятий нет",
            sourceURL: "https://www.chuc.ru/newlk/schedule/"
        )

        XCTAssertTrue(snapshot.lessons.isEmpty)
        XCTAssertEqual(snapshot.groupName, "ИС-1-25")
    }
}
