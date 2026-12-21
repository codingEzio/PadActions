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

struct ButtonGuide: View {
    @ObservedObject var state: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("盖世小鸡 · 启明星 2").font(.headline)
                Spacer()
                Text("示例布局 · 正面朝向自己").font(.caption).foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                let s = geo.size.width / 540
                ZStack {
                    Shell().fill(LinearGradient(colors: [Color(red:0.17,green:0.25,blue:0.31),
                        Color(red:0.055,green:0.10,blue:0.16)], startPoint: .top, endPoint: .bottom))
                    Circle().fill(.black.opacity(0.35)).frame(width: 113*s).position(x:198*s,y:217*s)
                    ForEach(PadKey.layout) { item in
                        let held = state.router.held.contains(item.id)
                        let selected = state.selected == item.id
                        let recent = state.lastInput == item.id
                        let mapped = state.profile[item.id] != nil
                        let available = state.buttons.contains(item.id)
                        Button { state.selected = item.id } label: {
                            Text(item.mark).font(.system(size: (item.mark.count == 1 ? 20 : 14)*s,
                                weight: .semibold, design: .rounded))
                                .foregroundStyle(held || selected ? Color.black : .white)
                                .frame(width: item.width*s,height:item.height*s)
                                .background {
                                    Capsule(style: .circular).fill(recent ? Color.yellow : mapped ? Color.mint : .white.opacity(0.3))
                                    Capsule(style: .circular).fill(held ? Color.yellow : selected ? Color.mint :
                                        Color(red:0.07,green:0.13,blue:0.19)).padding(recent || mapped ? 2 : 1)
                                }
                        }.buttonStyle(.plain).disabled(!available).opacity(available ? 1 : 0.42)
                            .accessibilityLabel(state.label(item.id)).help(item.hint)
                            .position(x:item.x*s,y:item.y*s)
                    }
                    ForEach([("左摇杆按下",106,184),("右摇杆按下",342,276),("十字键",198,287),
                             ("面键",420,218),("后排 · L2 / R2",270,19),("前排 · L1 / R1",270,55)], id: \.0) { label in
                        Text(label.0).font(.system(size:13*s,weight:.medium))
                            .foregroundStyle(label.2 < 70 || label.2 > 260 ? Color.primary : Color.white)
                            .position(x:CGFloat(label.1)*s,y:CGFloat(label.2)*s)
                    }
                }
            }.aspectRatio(540/330.0,contentMode:.fit).frame(maxWidth: 530).frame(maxWidth:.infinity)
            if !state.selected.isEmpty {
                Text(state.label(state.selected) + "  ·  " + PadKey.hint(state.selected))
                    .font(.callout).fixedSize(horizontal:false,vertical:true)
            }
            Text("中间小键请实按核对。截图键、M 功能键和背面 L4 / R4 未必单独上报。")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }
    }
}
