import WindDownCore
import Foundation

/// The user's rules and choices, kept in UserDefaults.
@MainActor
final class SettingsStore: ObservableObject {
    /// In order: when two rules are on at once, the one higher up wins.
    @Published var rules: [Rule] { didSet { save(rules, Keys.rules) } }
    /// Pause, snooze and skip.
    @Published var overrides: Overrides { didSet { save(overrides, Keys.overrides) } }
    /// Shows the time left until bedtime next to the moon in the menu bar.
    @Published var showsCountdown: Bool { didSet { defaults.set(showsCountdown, forKey: Keys.showsCountdown) } }
    /// How close bedtime has to be for the countdown to show, in hours.
    @Published var countdownHours: Int { didSet { defaults.set(countdownHours, forKey: Keys.countdownHours) } }

    let defaults: UserDefaults

    private enum Keys {
        static let rules = "rules"
        static let overrides = "overrides"
        static let showsCountdown = "showsCountdown"
        static let countdownHours = "countdownHours"
    }

    init(defaults: UserDefaults = .standard, rules: [Rule]? = nil) {
        self.defaults = defaults
        let decoder = JSONDecoder()
        if let rules {
            self.rules = rules
        } else if let data = defaults.data(forKey: Keys.rules), let saved = try? decoder.decode([Rule].self, from: data) {
            self.rules = saved
        } else {
            // A first run: two rules to start from, which the user can change or remove.
            self.rules = Rule.samples()
        }
        overrides = defaults.data(forKey: Keys.overrides).flatMap { try? decoder.decode(Overrides.self, from: $0) } ?? Overrides()
        showsCountdown = defaults.object(forKey: Keys.showsCountdown) as? Bool ?? true
        countdownHours = defaults.object(forKey: Keys.countdownHours) as? Int ?? 2
        if rules == nil, defaults.data(forKey: Keys.rules) == nil { save(self.rules, Keys.rules) }
    }

    func rule(id: UUID) -> Rule? { rules.first { $0.id == id } }

    func update(_ rule: Rule) {
        guard let index = rules.firstIndex(where: { $0.id == rule.id }), rules[index] != rule else { return }
        rules[index] = rule
    }

    /// Adds a rule at the bottom of the list, where it wins over nothing, and returns it.
    @discardableResult
    func addRule() -> Rule {
        var name = "New rule"
        var n = 2
        while rules.contains(where: { $0.name == name }) {
            name = "New rule \(n)"
            n += 1
        }
        let rule = Rule(name: name, remindsToWindDown: false)
        rules.append(rule)
        return rule
    }

    @discardableResult
    func duplicate(_ rule: Rule) -> Rule {
        var copy = rule
        copy.id = UUID()
        copy.name = rule.name + " copy"
        let index = (rules.firstIndex { $0.id == rule.id } ?? rules.count - 1) + 1
        rules.insert(copy, at: min(index, rules.count))
        return copy
    }

    func remove(_ rule: Rule) {
        rules.removeAll { $0.id == rule.id }
    }

    func move(_ rule: Rule, by offset: Int) {
        guard let index = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        let target = index + offset
        guard rules.indices.contains(target) else { return }
        rules.swapAt(index, target)
    }

    private func save<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
}
