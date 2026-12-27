import SwiftUI

/// خانة الكتابة بنفس ستايل التصميم
struct SilaTextField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        TextField(placeholder, text: $text)
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(.white, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.silaBorder))
            .submitLabel(.done)
    }
}
