#if os(iOS)
  import SwiftUI

  struct FeedbackComposer: View {
    @State private var store: ComposerStore
    @State private var discardConfirmationPresented = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @FocusState private var titleFocused: Bool
    let onSubmitted: (FeatureRequest) -> Void

    init(service: any FeedbackService, onSubmitted: @escaping (FeatureRequest) -> Void) {
      _store = State(initialValue: ComposerStore(service: service))
      self.onSubmitted = onSubmitted
    }

    var body: some View {
      NavigationStack {
        Form {
          Section {
            Picker(selection: $store.category) {
              ForEach(FeedbackCategory.allCases) { category in
                Text(category.titleKey, bundle: .module).tag(category)
              }
            } label: {
              Text("Feedback type", bundle: .module)
            }
            .pickerStyle(.segmented)
            .disabled(store.isSubmitting)
          } header: {
            Text("Feedback type", bundle: .module)
          }
          Section {
            TextField(text: $store.title, axis: .vertical) {
              Text("A short, clear title", bundle: .module)
            }
            .focused($titleFocused)
            .accessibilityLabel(Text("Title", bundle: .module))
            .disabled(store.isSubmitting)
          } header: {
            Text("Title", bundle: .module)
          } footer: {
            Text(
              verbatim:
                "\(store.title.unicodeScalars.count.formatted(.number.locale(locale))) / \(120.formatted(.number.locale(locale)))"
            )
          }
          Section {
            TextField(text: $store.description, axis: .vertical) {
              switch store.category {
              case .feature:
                Text("What would you like to see? How would it help you?", bundle: .module)
              case .bug:
                Text("What happened? How can we reproduce it?", bundle: .module)
              case .other:
                Text("Share the details of your feedback.", bundle: .module)
              }
            }
            .lineLimit(6...14)
            .accessibilityLabel(Text("Description", bundle: .module))
            .disabled(store.isSubmitting)
          } header: {
            Text("Description", bundle: .module)
          } footer: {
            Text(
              verbatim:
                "\(store.description.unicodeScalars.count.formatted(.number.locale(locale))) / \(5000.formatted(.number.locale(locale)))"
            )
          }
          if let error = store.errorMessage {
            Section {
              Label(error, systemImage: "exclamationmark.circle")
                .foregroundStyle(.red)
                .accessibilityLabel(error)
            }
          }
          Section {
            Text(
              "No account needed. Your feedback will be visible to everyone using this app.",
              bundle: .module
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
          }
        }
        .navigationTitle(Text("Send feedback", bundle: .module))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button(role: .cancel) {
              if store.hasUnsavedInput {
                discardConfirmationPresented = true
              } else {
                dismiss()
              }
            } label: {
              Text("Cancel", bundle: .module)
            }
            .disabled(store.isSubmitting)
          }
          ToolbarItem(placement: .confirmationAction) {
            Button {
              titleFocused = false
              Task {
                if let request = await store.submit() {
                  onSubmitted(request)
                  dismiss()
                }
              }
            } label: {
              if store.isSubmitting {
                ProgressView().accessibilityLabel(Text("Sending", bundle: .module))
              } else {
                Text("Send", bundle: .module).fontWeight(.semibold)
              }
            }
            .disabled(!store.isValid || store.isSubmitting)
          }
        }
        .interactiveDismissDisabled(store.isSubmitting || store.hasUnsavedInput)
        .confirmationDialog(
          Text("Discard draft?", bundle: .module),
          isPresented: $discardConfirmationPresented,
          titleVisibility: .visible
        ) {
          Button(role: .destructive) {
            dismiss()
          } label: {
            Text("Discard", bundle: .module)
          }
          Button(role: .cancel) {
          } label: {
            Text("Keep Editing", bundle: .module)
          }
        }
      }
    }
  }
#endif
