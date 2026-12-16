import Foundation

@main
struct IslandPolicyTests {
    static func main() {
        var count = 0
        func check(_ condition: @autoclosure () -> Bool, _ name: String) {
            precondition(condition(), name)
            count += 1
        }
        check(IslandPolicy.allKinds.count == 25,"all 25 tools")
        check(IslandPolicy.backgroundKinds.isSubset(of:IslandPolicy.allKinds),"background tools valid")
        check(IslandPolicy.foregroundOnlyKinds.isDisjoint(with:IslandPolicy.backgroundKinds),"no conflicting policies")
        for kind in IslandPolicy.allKinds {
            let foreground = IslandPolicy.mode(kind:kind,background:false,active:true,hasReading:true,error:false)
            let background = IslandPolicy.mode(kind:kind,background:true,active:true,hasReading:true,error:false)
            if IslandPolicy.backgroundKinds.contains(kind) { check(background == .live,"background-capable "+kind) }
            else { check(background != .live,"no false background live "+kind) }
            if kind != "zapier" && kind != "nfc" { check(foreground == .live,"foreground live "+kind) }
        }
        for kind in IslandPolicy.foregroundOnlyKinds {
            check(IslandPolicy.mode(kind:kind,background:true,active:true,hasReading:true,error:false) == .paused,"pause or snapshot "+kind)
        }
        check(IslandPolicy.mode(kind:"noise",background:true,active:false,hasReading:false,error:false) == .ready,"mic not started")
        check(IslandPolicy.mode(kind:"drive",background:true,active:true,hasReading:false,error:false) == .waiting,"no GPS fix")
        check(IslandPolicy.mode(kind:"steps",background:true,active:true,hasReading:true,error:false,backgroundEnabled:false) == .snapshot,"steps snapshot")
        check(IslandPolicy.mode(kind:"internetPro",background:true,active:false,hasReading:true,error:false,finished:true) == .result,"completed internet result")
        check(IslandPolicy.mode(kind:"internetPro",background:false,active:false,hasReading:false,error:false,finished:true) == .unavailable,"failed internet result")
        check(IslandPolicy.mode(kind:"vision",background:false,active:true,hasReading:true,error:true) == .unavailable,"permission failure")
        check(IslandPolicy.effective(nil,stale:false) == .paused,"legacy state not assumed live")
        check(IslandPolicy.effective(.live,stale:true) == .snapshot,"stale live is not live")
        check(IslandPolicy.effective(.live,stale:true,kind:"vision") == .paused,"stale camera hides measurement")
        check(IslandPolicy.effective(.live,stale:true,kind:"bluetooth") == .snapshot,"stale BLE is a snapshot")
        check(IslandPolicy.mode(kind:"bluetooth",background:true,active:false,hasReading:false,error:false,backgroundEnabled:false) == .paused,"BLE without sample is paused")
        check(IslandPolicy.canFreeze("bluetooth") && !IslandPolicy.canFreeze("vision"),"snapshot permission distinction")
        check(IslandPolicy.effective(.waiting,stale:true) == .paused,"stale wait is paused")
        check(IslandPolicy.effective(.result,stale:true) == .result,"static result unaffected")
        check(IslandPolicy.staleAfter(.live,kind:"charge") == 9,"live stale deadline")
        check(IslandPolicy.staleAfter(.snapshot,kind:"charge") == nil,"snapshot no deadline")
        for kind in IslandPolicy.backgroundKinds {
            check(IslandPolicy.mode(kind:kind,background:true,active:true,hasReading:true,error:false,backgroundEnabled:false) == .snapshot,"disabled background freezes "+kind)
        }
        check(IslandPolicy.canContinue("bluetooth",enabled:true),"BLE opt-in")
        check(!IslandPolicy.canContinue("vision",enabled:true),"no background camera")
        print("PASS \(count) policy checks")
    }
}
