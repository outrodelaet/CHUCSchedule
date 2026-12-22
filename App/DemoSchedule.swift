import Foundation

enum DemoSchedule {
    static func makeSnapshot() -> ScheduleSnapshot {
        var calendar = Calendar.current
        calendar.firstWeekday = 2

        let today = calendar.startOfDay(for: Date())
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today) ?? today

        func day(_ offset: Int) -> String {
            let date = calendar.date(byAdding: .day, value: offset, to: monday) ?? monday
            return ScheduleStore.dateKey(for: date)
        }

        let lessons = [
            // Monday
            ScheduleLesson(dateKey: day(0), startTime: "11:30", endTime: nil,
                subject: "Элементы высшей математики", room: "502",
                teacher: "Овчинникова А.С.", lessonType: "Консультация"),
            ScheduleLesson(dateKey: day(0), startTime: "13:10", endTime: nil,
                subject: "Безопасность жизнедеятельности", room: "205",
                teacher: "Полищук Н.О.", lessonType: "Практика"),
            ScheduleLesson(dateKey: day(0), startTime: "15:00", endTime: nil,
                subject: "Физическая культура", room: "Спортзал",
                teacher: "Пахомов В.А.", lessonType: "Практика"),

            // Tuesday
            ScheduleLesson(dateKey: day(1), startTime: "11:30", endTime: nil,
                subject: "Основы философии", room: "407",
                teacher: "Ровенских Н.В.", lessonType: "Консультация"),
            ScheduleLesson(dateKey: day(1), startTime: "13:10", endTime: nil,
                subject: "Элементы высшей математики", room: "502",
                teacher: "Овчинникова А.С.", lessonType: "Экзамен"),
            ScheduleLesson(dateKey: day(1), startTime: "15:00", endTime: nil,
                subject: "Дискретная математика с элементами математической логики", room: "205",
                teacher: "Губайдуллина Е.Р.", lessonType: "Консультация"),
            ScheduleLesson(dateKey: day(1), startTime: "16:40", endTime: nil,
                subject: "Архитектура аппаратных средств", room: "206",
                teacher: "Новохацкий С.О.", lessonType: "Консультация"),

            // Wednesday
            ScheduleLesson(dateKey: day(2), startTime: "15:00", endTime: nil,
                subject: "Проектирование и разработка интерфейсов пользователя", room: "207",
                teacher: "Яковец Н.В.", lessonType: "Практика"),
            ScheduleLesson(dateKey: day(2), startTime: "16:40", endTime: nil,
                subject: "Основы философии", room: "306",
                teacher: "Ровенских Н.В.", lessonType: "Экзамен"),

            // Thursday
            ScheduleLesson(dateKey: day(3), startTime: "11:30", endTime: nil,
                subject: "Дискретная математика с элементами математической логики", room: "205",
                teacher: "Губайдуллина Е.Р.", lessonType: "Экзамен"),
            ScheduleLesson(dateKey: day(3), startTime: "13:10", endTime: nil,
                subject: "История", room: "309",
                teacher: "Бустубаева Н.Н.", lessonType: "Практика")
        ]

        return ScheduleSnapshot(
            groupName: "ИС-1-25",
            lessons: lessons,
            updatedAt: Date(),
            sourceURL: "DEMO",
            status: "ДЕМО-ДАННЫЕ ПО ПРИМЕРУ РАСПИСАНИЯ. Это не синхронизация с порталом ЧЮК."
        )
    }
}
