import SwiftUI

// Coordinates are for a front-facing reference, not a hardware identification.
struct PadKey: Identifiable {
    let id: String
    let mark: String
    let x: CGFloat
    let y: CGFloat
    let width: CGFloat
    let height: CGFloat
    let hint: String

    init(_ id: String, _ mark: String, _ x: CGFloat, _ y: CGFloat,
         _ w: CGFloat, _ h: CGFloat, _ hint: String) {
        self.id = id
        self.mark = mark
        self.x = x
        self.y = y
        width = w
        height = h
        self.hint = hint
    }

    static let layout = [
        PadKey("Left Trigger", "LT · 左扳机", 127, 19, 122, 30, "左食指下方，靠背面的长行程键。"),
        PadKey("Right Trigger", "RT · 右扳机", 413, 19, 122, 30, "右食指下方，靠背面的长行程键。"),
        PadKey("Left Shoulder", "LB · 左肩键", 127, 55, 122, 30, "顶部左边，靠正面的短按键。"),
        PadKey("Right Shoulder", "RB · 右肩键", 413, 55, 122, 30, "顶部右边，靠正面的短按键。"),
        PadKey("Left Thumbstick Button", "LS / L3", 118, 131, 68, 68, "左上方的摇杆，朝手柄内部按下，不用推方向。"),
        PadKey("Right Thumbstick Button", "RS / R3", 342, 220, 68, 68, "右下方的摇杆，垂直按到咔哒一声再松开。"),
        PadKey("Direction Pad Up", "↑", 198, 182, 36, 36, "左下圆盘十字键的上边。"),
        PadKey("Direction Pad Down", "↓", 198, 252, 36, 36, "左下圆盘十字键的下边。"),
        PadKey("Direction Pad Left", "←", 163, 217, 36, 36, "左下圆盘十字键的左边。"),
        PadKey("Direction Pad Right", "→", 233, 217, 36, 36, "左下圆盘十字键的右边。"),
        PadKey("Button A", "A", 420, 181, 36, 36, "右侧四个面键中最下方的一颗。"),
        PadKey("Button B", "B", 459, 142, 36, 36, "右侧四个面键中最右边的一颗。"),
        PadKey("Button X", "X", 381, 142, 36, 36, "右侧四个面键中最左边的一颗。"),
        PadKey("Button Y", "Y", 420, 103, 36, 36, "右侧四个面键中最上方的一颗。"),
        PadKey("Button Options", "视图", 208, 120, 53, 30, "参考双框标记的视图键。兼容模式下请实按确认。"),
        PadKey("Button Menu", "菜单", 332, 120, 53, 30, "参考三横线菜单键。兼容模式下请实按确认。"),
        PadKey("Button Home", "主页", 270, 105, 54, 34, "手柄上的品牌标志键，系统可能拦截。")
    ]
    static let identifiers = Set(layout.map(\.id))
    static func hint(_ id: String) -> String {
        if id == "Touchpad Button" { return "这是系统上报的事件名。暂停后逐个按中间小键，看哪个会点亮它。" }
        return layout.first { $0.id == id }?.hint ?? "按实体键核对系统输入。"
    }
}

private struct Shell: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 120,y: 69))
        p.addLine(to: CGPoint(x: 420,y: 69))
        p.addCurve(to: CGPoint(x: 520,y: 277),control1: CGPoint(x: 502,y: 69),control2: CGPoint(x: 515,y: 200))
        p.addCurve(to: CGPoint(x: 450,y: 302),control1: CGPoint(x: 525,y: 323),control2: CGPoint(x: 474,y: 334))
        p.addLine(to: CGPoint(x: 401,y: 260))
        p.addQuadCurve(to: CGPoint(x: 368,y: 257),control: CGPoint(x: 392,y: 249))
        p.addQuadCurve(to: CGPoint(x: 317,y: 257),control: CGPoint(x: 342,y: 273))
        p.addLine(to: CGPoint(x: 223,y: 257))
        p.addQuadCurve(to: CGPoint(x: 172,y: 257),control: CGPoint(x: 198,y: 273))
        p.addQuadCurve(to: CGPoint(x: 139,y: 260),control: CGPoint(x: 148,y: 249))
        p.addLine(to: CGPoint(x: 90,y: 302))
        p.addCurve(to: CGPoint(x: 20,y: 277),control1: CGPoint(x: 66,y: 334),control2: CGPoint(x: 15,y: 323))
        p.addCurve(to: CGPoint(x: 120,y: 69),control1: CGPoint(x: 25,y: 200),control2: CGPoint(x: 38,y: 69))
        p.closeSubpath()
        return p.applying(.init(scaleX: rect.width/540, y: rect.height/330))
    }
}

private struct KeyCap: View {
    let item: PadKey
    let scale: CGFloat
    let active, held, mapped, seen, edited: Bool
    let hover: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var ink: Color {
        if active || held { return .black }
        switch item.id {
        case "Button Y": return .yellow
        case "Button A": return .mint
        case "Button B": return Color(red:1,green:0.53,blue:0.5)
        case "Button X": return Color(red:0.49,green:0.8,blue:1)
        default: return .white
        }
    }
    var body: some View {
        let stick = item.id.hasSuffix("Thumbstick Button")
        let dpad = item.id.hasPrefix("Direction Pad")
        let shape = RoundedRectangle(cornerRadius: (dpad ? 8 : item.height/2)*scale, style: .circular)
        let top = held ? Color.yellow : active ? .mint : Color(white:hover ? 0.38 : 0.23)
        let bottom = held ? Color.orange : active ? .teal : Color(white:0.095)
        ZStack {
            if stick {
                Circle().fill(.black.opacity(0.72))
                    .overlay(Circle().stroke(.white.opacity(0.23),lineWidth:1)).padding(-7*scale)
            }
            shape.fill(Color(white:0.055)).offset(y:4*scale)
            shape.fill(LinearGradient(colors:[top,bottom],startPoint:.top,endPoint:.bottom))
                .overlay(shape.strokeBorder(hover || active ? Color.white : .white.opacity(0.26),
                                            lineWidth:hover || active ? 2 : 1))
                .shadow(color:.black.opacity(0.4),radius:2,y:2)
            if stick {
                Circle().fill(LinearGradient(colors:[.black.opacity(0.42),.white.opacity(0.06)],
                                             startPoint:.top,endPoint:.bottom)).padding(5*scale)
            }
            Text(item.mark)
                .font(.system(size:max(12,(item.mark.count == 1 ? 22 : stick ? 14 : 15)*scale),
                              weight:.bold,design:.rounded))
                .lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(ink)
            if mapped || edited || seen {
                Image(systemName:edited ? "pencil.circle.fill" : mapped ? "checkmark.circle.fill" : "circle.fill")
                    .font(.system(size:max(10,(mapped || edited ? 18 : 8)*scale)))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(edited ? Color.orange : Color.mint, Color.black)
                    .background(.black,in:Circle())
                    .accessibilityHidden(true)
                    .position(x:item.width*scale*0.90,y:item.height*scale*0.12)
            }
        }.frame(width:item.width*scale,height:item.height*scale)
            .offset(y:reduced ? 0 : held ? 3 : hover ? -1 : 0)
            .contentShape(shape)
    }
}

struct ButtonGuide: View {
    let state: Model
    @Binding var hovered: String?
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width/540,geo.size.height/340)
            ZStack {
                Shell().fill(Color(white:0.07)).offset(y:8*s)
                    .shadow(color:.black.opacity(0.36),radius:10*s,y:6*s)
                Shell().fill(LinearGradient(colors:[Color(red:0.36,green:0.43,blue:0.50),Color(red:0.20,green:0.26,blue:0.31),
                    Color(red:0.12,green:0.16,blue:0.21),Color(red:0.06,green:0.08,blue:0.12)],startPoint:.top,endPoint:.bottom))
                    .overlay(Shell().stroke(.white.opacity(0.28),lineWidth:1))
                ForEach([65,475],id:\.self) { x in
                    Capsule().fill(LinearGradient(colors:[.black.opacity(0.02),.black.opacity(0.44)],
                                                   startPoint:.top,endPoint:.bottom))
                        .frame(width: 60*s,height:128*s)
                        .rotationEffect(.degrees(x == 65 ? 21 : -21))
                        .position(x:CGFloat(x)*s,y:249*s)
                }
                Circle().fill(Color(white:0.09)).overlay(Circle().stroke(.white.opacity(0.2)))
                    .frame(width:113*s,height:113*s).position(x:198*s,y:217*s)
                ForEach(PadKey.layout) { item in
                    control(item, s)
                }
                ForEach([("左摇杆",108,189),("面键",430,222),("十字键",198,293),
                         ("右摇杆",342,293),("后排  L2 / R2",270,19),("前排  L1 / R1",270,55)],id:\.0) { label in
                    Text(label.0).font(.system(size:max(12,14*s),weight:.semibold))
                        .foregroundStyle(label.2 < 230 && label.2 > 80 ? Color.white : Color.primary)
                        .position(x:CGFloat(label.1)*s,y:CGFloat(label.2)*s).allowsHitTesting(false)
                }
            }.frame(width:540*s,height:330*s)
                .position(x:geo.size.width/2,y:geo.size.height/2)
        }
    }
    private func control(_ item: PadKey, _ s: CGFloat) -> some View {
        let id = item.id
        return MapButton(state: state, hovered: $hovered, item: item, scale: s,
                         label: state.label(id), action: state.profile[id]?.label,
                         available: state.buttons.contains(id), active: state.selected == id,
                         held: state.router.held.contains(id), seen: state.seen.contains(id),
                         edited: state.drafts[state.model]?[id] != nil, hover: hovered == id)
            .equatable()
            .position(x: item.x*s, y: item.y*s)
    }
}

// A key press only changes the previous and current caps. Keep the other
// controls and their native tracking / accessibility elements intact.
private struct MapButton: View, Equatable {
    let state: Model
    @Binding var hovered: String?
    let item: PadKey
    let scale: CGFloat
    let label: String
    let action: String?
    let available, active, held, seen, edited, hover: Bool

    static func == (a: Self, b: Self) -> Bool {
        a.state === b.state && a.item.id == b.item.id && a.scale == b.scale &&
        a.label == b.label && a.action == b.action && a.available == b.available &&
        a.active == b.active && a.held == b.held && a.seen == b.seen &&
        a.edited == b.edited && a.hover == b.hover
    }

    var body: some View {
        let cap = KeyCap(item: item, scale: scale, active: active, held: held,
                   mapped: action != nil, seen: seen, edited: edited, hover: hover)
        let title = action ?? "未设置"
        return Button(action: { state.selectOnMap(item.id) }, label: { cap })
            .buttonStyle(.plain).disabled(!available).opacity(available ? 1 : 0.46)
            .onHover { inside in
                if inside { hovered = item.id }
                else if hovered == item.id { hovered = nil }
            }
            .accessibilityLabel(label)
            .accessibilityAddTraits(active ? .isSelected : [])
            .accessibilityRemoveTraits(active ? [] : .isSelected)
            .accessibilityValue(title + (edited ? "，有草稿" : ""))
            .help(label + " · " + title + "\n" + item.hint)
    }
}
