import SwiftUI

/// زر فاتح: خلفيته بنفسجي خفيف ونصّه بنفسجي غامق
struct SoftButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.silaPrimary)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Color.silaSoft,
                            in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SoftButton(title: "إيقاف الاستماع") {}
        .padding()
}
