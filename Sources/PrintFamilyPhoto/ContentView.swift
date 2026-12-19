import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 48))
            Text(AppInfo.name)
                .font(.title)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
