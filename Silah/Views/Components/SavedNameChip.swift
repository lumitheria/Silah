import SwiftUI

/// زر الاسم السريع (مثل "سارة")
struct SavedNameChip: View {
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(name, systemImage: "person.crop.circle.badge.checkmark")
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(Color.silaSoft, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

/// قائمة "الأسماء المسجلة": تختارين منها أو تحذفين
struct SavedNamesMenu: View {
    let names: [String]
    let onSelect: (String) -> Void
    let onDelete: (String) -> Void

    var body: some View {
        Menu {
            Section("اختاري اسم") {
                ForEach(names, id: \.self) { name in
                    Button(name) { onSelect(name) }
                }
            }
            Section("حذف") {
                ForEach(names, id: \.self) { name in
                    Button(role: .destructive) { onDelete(name) } label: {
                        Label(name, systemImage: "trash")
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text("الأسماء المسجلة").font(.footnote)
                Image(systemName: "chevron.down").font(.caption)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 12)
            .frame(height: 48)
            .background(.white, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.silaBorder))
        }
    }
}
