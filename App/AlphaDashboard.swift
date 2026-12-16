import SwiftUI

enum AlphaCategory: String, CaseIterable, Identifiable {
    case all, control, sensors, pro, favorites
    var id:String { rawValue }
    var title:String {
        switch self {
        case .all:return "الكل"
        case .control:return "التحكم"
        case .sensors:return "الحساسات"
        case .pro:return "ألفا برو"
        case .favorites:return "المفضلة"
        }
    }
    var icon:String {
        switch self {
        case .all:return "square.grid.2x2"
        case .control:return "slider.horizontal.3"
        case .sensors:return "waveform.path"
        case .pro:return "sparkles"
        case .favorites:return "star"
        }
    }
}

final class AlphaFocusModel: ObservableObject {
    @Published var state: AlphaAttributes.ContentState?
}

struct AlphaSearchBar: View {
    @Binding var query:String
    var body:some View {
        HStack(spacing:10) {
            Image(systemName:"magnifyingglass").foregroundStyle(holdingsGold)
            TextField("ابحث في 25 أداة",text:$query)
                .font(.subheadline)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query="" } label: { Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("مسح البحث")
            }
        }.padding(13).alphaPanel(holdingsGold)
    }
}

struct AlphaCategoryRail: View {
    @Binding var selection:AlphaCategory
    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:7) {
                ForEach(AlphaCategory.allCases) { group in
                    Button {
                        withAnimation(reduceMotion ? nil : .spring(response:0.36,dampingFraction:0.82)) { selection=group }
                    } label: {
                        HStack(spacing:5) {
                            Image(systemName:group.icon).font(.system(size:12,weight:.semibold))
                            Text(group.title).font(.system(size:12,weight:.semibold)).fixedSize()
                        }
                        .padding(.horizontal,13).padding(.vertical,11)
                        .foregroundStyle(selection == group ? Color.black : Color.white.opacity(0.7))
                        .background {
                            if selection == group {
                                Capsule().fill(LinearGradient(colors:[Color(red:0.98,green:0.86,blue:0.61),holdingsGold],startPoint:.topLeading,endPoint:.bottomTrailing))
                                    .matchedGeometryEffect(id:"active",in:namespace)
                            } else {
                                Capsule().fill(.white.opacity(0.045))
                            }
                        }
                    }.buttonStyle(AlphaPressStyle())
                    .accessibilityAddTraits(selection == group ? .isSelected : [])
                }
            }.padding(.vertical,2)
        }
    }
}

struct AlphaSectionHeading: View {
    let title:String
    let count:Int
    var body:some View {
        HStack(alignment:.center,spacing:8) {
            Capsule().fill(holdingsGold).frame(width:3,height:18)
            Text(title).font(.title3.weight(.bold))
            Spacer()
            Text("\(count) أدوات").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }.padding(.top,5)
    }
}

struct AlphaFocusCard<Selection:View>: View {
    @ObservedObject var model:AlphaFocusModel
    let selected:ToolID?
    let onOpen:(String)->Void
    @ViewBuilder var selection:()->Selection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Label("الجزيرة المباشرة",systemImage:"capsule.fill")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                selection().labelsHidden()
            }
            if let state=model.state,let id=selected {
                Button { onOpen(id.rawValue) } label: {
                    let mode=state.islandMode ?? .waiting
                    HStack(spacing:12) {
                        HStack(spacing:5) {
                            Image(systemName:state.symbol).font(.system(size:12,weight:.semibold)).foregroundStyle(IslandDisplay.color(state,mode))
                            Spacer(minLength:0)
                            IslandCompactReadout(state:state,mode:mode)
                        }
                        .padding(.horizontal,10).frame(width:132,height:35)
                        .background(.black,in:Capsule())
                        .overlay { Capsule().strokeBorder(IslandDisplay.color(state,mode).opacity(0.35),lineWidth:1) }
                        VStack(alignment:.leading,spacing:3) {
                            Text(id.title).font(.caption.weight(.medium)).foregroundStyle(Tint.color(state.tint))
                            Text(mode.title).font(.system(size:18,weight:.semibold,design:.rounded))
                                .lineLimit(1).minimumScaleFactor(0.4)
                                .contentTransition(.numericText())
                                .animation(reduceMotion ? nil : .easeOut(duration:0.3),value:state.value)
                            Text(IslandPolicy.capability(state.kind)).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength:0)
                        Image(systemName:"chevron.left").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth:.infinity,alignment:.leading)
                }.buttonStyle(AlphaPressStyle())
            } else {
                HStack(spacing:12) {
                    Image(systemName:"capsule").font(.system(size:33,weight:.ultraLight)).foregroundStyle(holdingsGold)
                        .frame(width:74,height:62)
                        .background(holdingsGold.opacity(0.08),in:RoundedRectangle(cornerRadius:15))
                    VStack(alignment:.leading,spacing:5) {
                        Text("اختر أداة للجزيرة").font(.subheadline.weight(.semibold))
                        Text("قراءات مباشرة من الهاتف").font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
        }.padding(14).alphaPanel(holdingsGold)
    }
}
