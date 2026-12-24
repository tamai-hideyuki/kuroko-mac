import Domain
import Ports

final class FakeTabs: Tabs {
    var all: [Tab] = []
    var now: [Tab] = []
    var focused: [Tab] = []
    var closed: [Tab] = []
    var result = TabResult.done

    func list(in browser: String?) -> TabList { .found(all) }
    func current(in browser: String?) -> TabList { .found(now) }
    func focus(_ tab: Tab) -> TabResult {
        focused.append(tab)
        return result
    }
    func close(_ tab: Tab) -> TabResult {
        closed.append(tab)
        return result
    }
}
