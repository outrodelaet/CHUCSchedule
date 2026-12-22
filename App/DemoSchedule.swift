import Foundation

enum DemoSchedule {
    static func makeSnapshot() -> ScheduleSnapshot {
        let today = ScheduleStore.dateKey(for: Date())
        let lessons = [
            ScheduleLesson(
                dateKey: today, startTime: "11:30", endTime: nil,
                subject: "Основы философии", room: "407",
                teacher: "Ровенских Н.В.", lessonType: "Консультация"
            ),
            ScheduleLesson(
                dateKey: today, startTime: "13:10", endTime: nil,
                subject: "Элементы высшей математики", room: "502",
                teacher: "Овчинникова А.С.", lessonType: "Экзамен"
            ),
            ScheduleLesson(
                dateKey: today, startTime: "15:00", endTime: nil,
                subject: "Дискретная математика с элементами математической логики",
                room: "205", teacher: "Губайдуллина Е.Р.",
                lessonType: "Консультация"
            ),
            ScheduleLesson(
                dateKey: today, startTime: "16:40", endTime: nil,
                subject: "Архитектура аппаратных средств", room: "206",
                teacher: "Новохацкий С.О.", lessonType: "Консультация"
            )
        ]

        return ScheduleSnapshot(
            groupName: "ИС-1-25",
            lessons: lessons,
            updatedAt: Date(),
            sourceURL: "DEMO",
            status: "ДЕМО-ДАННЫЕ ДЛЯ ПРОВЕРКИ. Это не синхронизация с порталом ЧЮК."
        )
    }
}
