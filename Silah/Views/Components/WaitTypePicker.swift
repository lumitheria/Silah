import SwiftUI

/// زرين: اسم / رقم الدور — المختار يتلوّن
struct WaitTypePicker: View {
    @Binding var selection: WaitType

    var body: some View {
        HStack(spacing: 16) {
            ForEach(WaitType.allCases) { type in
                let isSelected = selection == type
                Button { selection = type } label: {
                    Text(type.title)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .foregroundStyle(.primary)
                        .background(isSelected ? Color.silaSoft : .white,
                                    in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? .clear : Color.silaBorder))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
