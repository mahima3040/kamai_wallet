import SwiftUI
import Observation

@MainActor
@Observable
final class BucketsViewModel {
    let store: WalletStore
    var selected: Bucket?
    var showAdd = false

    init(store: WalletStore) { self.store = store }

    var today: Date { store.profile?.simulatedDate ?? Date() }

    func move(from source: IndexSet, to destination: Int) {
        var ids = store.buckets.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        store.dependencies.manageBuckets.reorder(ids: ids)
        store.refresh()
    }

    func toggleAutopay(_ bucket: Bucket) {
        var updated = bucket
        updated.autopay.toggle()
        store.dependencies.manageBuckets.update(updated)
        store.refresh()
    }

    func updateTarget(_ bucket: Bucket, to amount: Int) {
        var updated = bucket
        updated.target = max(0, amount)
        store.dependencies.manageBuckets.update(updated)
        store.refresh()
        selected = store.buckets.first { $0.id == bucket.id }
    }

    func release(_ bucket: Bucket) {
        store.dependencies.manageBuckets.release(bucketID: bucket.id)
        store.refresh()
        selected = nil
        store.showToast("\(bucket.name) money moved back to bank")
    }

    func add(name: String, target: Int, dueDay: Int) {
        store.dependencies.manageBuckets.add(name: name, detail: "Custom bucket", icon: "tray.fill", target: target, dueDay: dueDay)
        store.refresh()
        store.showToast("\(name) bucket created")
    }
}

struct BucketsView: View {
    @State private var viewModel: BucketsViewModel

    init(store: WalletStore) {
        _viewModel = State(initialValue: BucketsViewModel(store: store))
    }

    var body: some View {
        List {
            Section {
                summary
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section {
                ForEach(viewModel.store.buckets) { bucket in
                    Button { viewModel.selected = bucket } label: {
                        BucketRow(bucket: bucket, today: viewModel.today)
                    }
                    .buttonStyle(.plain)
                }
                .onMove(perform: viewModel.move)
            } header: {
                Text("Fill order · tap Edit to reorder")
                    .font(PT.Font.caption.weight(.semibold)).textCase(nil)
            } footer: {
                Text("The top bucket fills first. Buckets are part of your one Paytm Wallet, not separate wallets.")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(PT.Color.canvas)
        .navigationTitle("Bill buckets")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
            ToolbarItem(placement: .topBarTrailing) {
                Button { viewModel.showAdd = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add bucket")
            }
        }
        .sheet(item: $viewModel.selected) { bucket in
            BucketDetailView(bucket: bucket, viewModel: viewModel)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $viewModel.showAdd) {
            AddBucketView { name, target, day in viewModel.add(name: name, target: target, dueDay: day) }
                .presentationDetents([.medium])
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: PT.Space.s) {
            Text("This month's bills").font(PT.Font.caption).foregroundStyle(.white.opacity(0.8))
            HStack(alignment: .firstTextBaseline) {
                Text(Rupee.format(viewModel.store.bucketTotal)).font(PT.Font.amountLarge).foregroundStyle(.white)
                Text("of \(Rupee.format(viewModel.store.bucketTargetTotal)) ready").font(PT.Font.headline).foregroundStyle(.white.opacity(0.75))
            }
            PTProgressBar(value: Double(viewModel.store.bucketTotal) / Double(max(viewModel.store.bucketTargetTotal, 1)), tint: PT.Color.cyan)
            if let profile = viewModel.store.profile, profile.earnerType == .dailySeller {
                Text("\(Rupee.percent(profile.billRate)) of each earning comes here when you close the day")
                    .font(PT.Font.caption).foregroundStyle(.white.opacity(0.8))
            } else {
                Text("Filled on payday, before anything else")
                    .font(PT.Font.caption).foregroundStyle(.white.opacity(0.8))
            }
        }
        .padding(PT.Space.l)
        .background(PT.headerGradient)
        .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))
    }
}

struct BucketRow: View {
    let bucket: Bucket
    let today: Date

    var body: some View {
        HStack(spacing: PT.Space.m) {
            PTIconBadge(systemName: bucket.icon, tint: PT.Color.navy, background: PT.Color.navyTint)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(bucket.name).font(PT.Font.headline).foregroundStyle(PT.Color.ink)
                    Spacer()
                    Text("\(Rupee.format(bucket.balance)) / \(Rupee.format(bucket.target))")
                        .font(PT.Font.caption.weight(.semibold)).foregroundStyle(PT.Color.ink)
                }
                PTProgressBar(value: bucket.progress, tint: bucket.isFull ? PT.Color.success : PT.Color.cyan, height: 6)
                HStack(spacing: 6) {
                    if bucket.isPaid(inMonthOf: today) {
                        PTChip(text: "Paid this month", icon: "checkmark.seal.fill", tint: PT.Color.success, background: PT.Color.successTint)
                        PTChip(text: "Next: \(DateText.ordinal(bucket.dueDay))", icon: "calendar")
                    } else {
                        PTChip(text: "Due \(DateText.ordinal(bucket.dueDay)) · \(DateMath.daysUntil(dueDay: bucket.dueDay, from: today)) days", icon: "calendar")
                        if bucket.autopay {
                            PTChip(text: bucket.payout == .billAutopay ? "Autopay" : "Auto-transfer", icon: "arrow.triangle.2.circlepath",
                                   tint: PT.Color.success, background: PT.Color.successTint)
                        }
                        if bucket.isFull {
                            PTChip(text: "Ready", icon: "checkmark", tint: PT.Color.success, background: PT.Color.successTint)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

struct BucketDetailView: View {
    let bucket: Bucket
    let viewModel: BucketsViewModel
    @State private var editingTarget = false
    @State private var confirmRelease = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: PT.Space.s) {
                        HStack {
                            PTIconBadge(systemName: bucket.icon, tint: PT.Color.navy, background: PT.Color.navyTint, size: 48)
                            TitleText(title: bucket.name, subtitle: bucket.detail, font: PT.Font.title)
                        }
                        Text("\(Rupee.format(bucket.balance)) / \(Rupee.format(bucket.target))").font(PT.Font.amountLarge)
                        PTProgressBar(value: bucket.progress, tint: bucket.isFull ? PT.Color.success : PT.Color.cyan)
                        Text(bucket.isFull ? "Full. This share now stays in your bank." : "\(Rupee.format(bucket.remaining)) more needed")
                            .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                    }
                    .padding(.vertical, PT.Space.s)
                }
                Section("Payment") {
                    LabeledContent("Due date", value: "\(DateText.ordinal(bucket.dueDay)) of every month")
                    LabeledContent(bucket.payout == .billAutopay ? "Biller" : "Beneficiary", value: bucket.payee)
                    LabeledContent("Method", value: bucket.payout == .billAutopay ? "Bill autopay (e-mandate)" : "Pre-registered transfer")
                    Toggle("Pay automatically on due date", isOn: Binding(get: { bucket.autopay }, set: { _ in viewModel.toggleAutopay(bucket) }))
                        .tint(PT.Color.cyan)
                    Button("Change monthly amount · \(Rupee.format(bucket.target))") { editingTarget = true }
                }
                Section {
                    Button("Move money back to bank", role: .destructive) { confirmRelease = true }
                        .disabled(bucket.balance == 0)
                } footer: {
                    Text("Emergency? Move bucket money back to your bank in one tap. Buckets are locked so bill money isn't spent by mistake.")
                }
            }
            .navigationTitle(bucket.name)
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Move \(Rupee.format(bucket.balance)) back to bank? The \(bucket.name.lowercased()) bucket will need to fill again.",
                                isPresented: $confirmRelease, titleVisibility: .visible) {
                Button("Move to bank", role: .destructive) { viewModel.release(bucket) }
            }
            .sheet(isPresented: $editingTarget) {
                AmountEditSheet(title: bucket.name, amount: bucket.target) { viewModel.updateTarget(bucket, to: $0) }
                    .presentationDetents([.height(300)])
            }
        }
    }
}

struct AddBucketView: View {
    let add: (String, Int, Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var target = 1000
    @State private var dueDay = 10

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name (e.g. School fees)", text: $name)
                TextField("Amount per month", value: $target, format: .number).keyboardType(.numberPad)
                Stepper("Due on the \(DateText.ordinal(dueDay))", value: $dueDay, in: 1...28)
            }
            .navigationTitle("New bucket")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { add(name, target, dueDay); dismiss() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || target <= 0)
                }
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}
