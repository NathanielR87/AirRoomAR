import SwiftUI

struct ContentView: View {
    @State private var ppm: Double = 650
    @State private var showAR = false

    var rating: String {
        switch ppm {
        case ..<800: return "Good"
        case ..<1000: return "Fair"
        default: return "Poor"
        }
    }

    var ratingColor: Color {
        switch ppm {
        case ..<800: return .green
        case ..<1000: return .yellow
        default: return .red
        }
    }

    var sphereCount: Int {
        // 1 sphere = about 25 ppm, capped so the room stays readable.
        min(Int(ppm / 25), 60)
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("AirRoom AR")
                .font(.largeTitle.bold())

            Text("See the CO2 in your room")
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                Text("\(Int(ppm)) ppm")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                Text(rating)
                    .font(.title3.bold())
                    .foregroundStyle(ratingColor)
                Text("\(sphereCount) spheres in AR")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Slider(value: $ppm, in: 400...2000, step: 25)
                .padding(.horizontal)

            HStack(spacing: 12) {
                Button("Fresh Room 386") { ppm = 386 }
                Button("Good Room 650") { ppm = 650 }
                Button("Classroom 1,275") { ppm = 1275 }
            }
            .buttonStyle(.bordered)
            .font(.caption)

            Button("Open AR - Place Air") {
                showAR = true
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Text("Needs a real iPhone or iPad. Walk slowly so ARKit can find the floor.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding()
        .fullScreenCover(isPresented: $showAR) {
            ARRoomView(ppm: Int(ppm))
                .ignoresSafeArea()
                .overlay(alignment: .topTrailing) {
                    Button("Done") { showAR = false }
                        .buttonStyle(.borderedProminent)
                        .padding()
                }
        }
    }
}

#Preview {
    ContentView()
}
