import SwiftUI

/// A thin bar above a terminal showing what an external harness reports for it:
/// a lifecycle stage, a one-line summary and a completion bar. Set and cleared
/// over the socket (`surface.status.set` / `surface.status.clear`); never persisted.
struct SurfaceStatusStrip: View {
    struct Model: Equatable {
        var tldr: String
        var stage: String
        /// The completion fraction in `0...1`, or `nil` for no bar.
        var progress: Double?
    }

    let model: Model

    var body: some View {
        HStack(spacing: 8) {
            if !model.stage.isEmpty {
                Text(verbatim: model.stage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            Text(verbatim: model.tldr)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let progress = model.progress {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .frame(width: 80)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("surface-status-strip")
    }
}
