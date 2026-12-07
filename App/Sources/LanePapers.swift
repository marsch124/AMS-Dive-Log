import SwiftUI
import Charts
import DiveCore

// The "papers" lane: Certificates and Instructor career.

private enum PapersView: String, CaseIterable, Identifiable {
    case ladder, wall, list
    var id: String { rawValue }
    var title: String { switch self { case .ladder: "Ladder"; case .wall: "Wall"; case .list: "List" } }
    var symbol: String { switch self { case .ladder: "stairs"; case .wall: "square.grid.2x2.fill"; case .list: "list.bullet" } }
    var tint: Tint { switch self { case .ladder: .lime; case .wall: .marigold; case .list: .sky } }
}

private enum PapersSheet: Identifiable {
    case certificate(String?), course(String?)
    var id: String {
        switch self { case .certificate(let i): "cert-\(i ?? "new")"; case .course(let i): "course-\(i ?? "new")" }
    }
}

// MARK: - Certificates

struct CertificatesScreen: View {
    @EnvironmentObject var store: Store
    @State private var diverID = ""
    @State private var view: PapersView = .ladder
    @State private var sheet: PapersSheet?

    var body: some View {
        let who = diverID.isEmpty ? (store.me?.id ?? "") : diverID
        let data = store.data
        let papers = data.live(data.certificates).filter { $0.diverID == who }
        Page {
            if data.liveDivers.count > 1 {
                Flow {
                    ForEach(data.liveDivers) { d in Chip(title: d.firstName, symbol: "person.fill", on: who == d.id) { diverID = d.id } }
                }
                .accessibilityElement(children: .contain).accessibilityIdentifier("papers.who")
            }
            HStack(spacing: 6) {
                ForEach(PapersView.allCases) { v in
                    let on = view == v
                    Button { view = v } label: {
                        Label(v.title, systemImage: v.symbol).font(.subheadline.weight(.semibold))
                            .foregroundStyle(on ? v.tint.ink : v.tint.color)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(on ? v.tint.color : v.tint.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(v.tint.color, lineWidth: 1.5))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .accessibilityElement(children: .contain).accessibilityIdentifier("papers.view")
            Button { sheet = .certificate(nil) } label: { Label("Add a certificate", systemImage: "plus") }
                .buttonStyle(MainButtonStyle()).accessibilityIdentifier("papers.add")
            if papers.isEmpty {
                EmptyInvite(symbol: "person.text.rectangle", title: "Add the first certificate, and the ladder starts to grow.")
            } else {
                switch view {
                case .ladder:
                    let ladders = Papers.ladders(data, diverID: who)
                    if ladders.isEmpty { EmptyInvite(symbol: "chart.bar.xaxis.ascending", title: "The ladder is made of diver certificates and instructor ratings. Other papers are in the List.") }
                    PapersLadder(ladders: ladders)
                case .wall: wall(papers)
                case .list: list(who: who)
                }
            }
            courses(who: who)
        }
        .toolbar { ToolbarItem(placement: .primaryAction) { PrintButton(.certificates(diverID: who)).labelStyle(.titleAndIcon) } }
        .sheet(item: $sheet) { s in
            switch s {
            case .certificate(let id): CertificateEditor(certificateID: id, diverID: who).part(Part.certificates.tint)
            case .course(let id): CourseEditor(courseID: id, diverID: who).part(Part.certificates.tint)
            }
        }
        .onAppear { if RunMode.showKey == "certForm" { sheet = .certificate(nil) } }
    }

    private func wall(_ papers: [Certificate]) -> some View {
        let sorted = papers.sorted { (Papers.ladderKind(of: $0).rawValue, $0.issueDay, $0.id) < (Papers.ladderKind(of: $1).rawValue, $1.issueDay, $1.id) }
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 6)], spacing: 6) {
            ForEach(sorted) { c in
                let tint = PapersPalette.tint(c)
                NavigationLink(value: Route.certificate(c.id)) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let pic = frontPicture(c) {
                            FileThumb(id: pic, side: 150, wholeCard: true).frame(maxWidth: .infinity)
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(tint.color, lineWidth: 2))
                        } else {
                            PapersDrawnCard(cert: c, who: store.name(of: c.diverID))
                        }
                        Text(Papers.shownTitle(c) + (Day.year(c.issueDay).isEmpty ? "" : " · " + Day.year(c.issueDay))).font(.footnote.weight(.semibold)).foregroundStyle(tint.color).lineLimit(2).multilineTextAlignment(.leading)
                    }
                    .padding(4)
                    .background(tint.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("papers.card.\(c.id)")
            }
        }
        .accessibilityIdentifier("papers.wall")
    }
    private func frontPicture(_ c: Certificate) -> String? {
        c.fileIDs.first { id in store.data.file(id).map { $0.ext != "pdf" && $0.kind != "pdf" } ?? false }
    }

    private func list(who: String) -> some View {
        ForEach(Papers.grouped(store.data, diverID: who), id: \.group) { g in
            Card {
                Heading(g.group.title, symbol: g.group == .instructor ? "graduationcap" : (g.group == .diving ? "person.text.rectangle" : "doc.text"))
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(g.papers) { c in PapersRow(cert: c) }
                }
            }
            .accessibilityIdentifier("papers.group.\(g.group.rawValue)")
        }
    }

    private func courses(who: String) -> some View {
        let list = Papers.courses(store.data, diverID: who)
        return Card {
            HStack {
                Heading("Courses taken", symbol: "book")
                Spacer()
                Button { sheet = .course(nil) } label: { Label("Add a course", systemImage: "plus") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("papers.addCourse")
            }
            if list.isEmpty { Label("Courses you took, with the teacher and the certificate they led to.", systemImage: "graduationcap.fill").font(.footnote).foregroundStyle(Tint.magenta.color) }
            ForEach(list) { c in
                let tint = PapersPalette.tint(agency: c.agency)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "graduationcap.fill", tint: tint, size: 38)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(c.title + (c.agency.isEmpty ? "" : " · " + c.agency)).font(.body.weight(.semibold)).foregroundStyle(tint.color)
                            Text(range(c)).font(.footnote).foregroundStyle(Look.quiet)
                        }
                    }
                    FactGrid(minimum: 150) {
                        if !c.teacherID.isEmpty, let p = store.data.contact(c.teacherID) {
                            NavigationLink(value: Route.contact(p.id)) {
                                HStack(spacing: 4) { Fact("Teacher", p.name); Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Tint.magenta.color) }.frame(minHeight: 36)
                            }.buttonStyle(.plain)
                        } else if !c.teacher.isEmpty { Fact("Teacher", c.teacher) }
                        if !c.place.isEmpty { Fact("Place", c.place) }
                        if let cert = store.data.live(store.data.certificates).first(where: { $0.id == c.certificateID }) {
                            NavigationLink(value: Route.certificate(cert.id)) {
                                HStack(spacing: 4) { Fact("Led to", Papers.shownTitle(cert)); Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Tint.lime.color) }.frame(minHeight: 36)
                            }.buttonStyle(.plain)
                        }
                    }
                    if !c.notes.isEmpty { Text(c.notes).font(.footnote).foregroundStyle(Look.quiet) }
                    HStack(spacing: 6) {
                        Button { sheet = .course(c.id) } label: { Label("Change", systemImage: "pencil").frame(maxWidth: .infinity) }.buttonStyle(SmallButtonStyle())
                        Button { store.remove(c.id, in: \.courses, undoWord: "Course") } label: { Label("Remove", systemImage: "minus.circle.fill").frame(maxWidth: .infinity) }.buttonStyle(SmallButtonStyle()).part(.coral)
                    }
                }
                .padding(6)
                .background(tint.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityIdentifier("papers.course.\(c.id)")
            }
        }
    }
    private func range(_ c: CourseTaken) -> String {
        if c.startDay.isEmpty && c.endDay.isEmpty { return "Days not said" }
        if c.endDay.isEmpty || c.endDay == c.startDay { return Day.shown(c.startDay.isEmpty ? c.endDay : c.startDay) }
        return c.startDay.isEmpty ? Day.shown(c.endDay) : "\(Day.shown(c.startDay)) to \(Day.shown(c.endDay))"
    }
}

// MARK: - One certificate

struct CertificatePage: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let certificateID: String
    @State private var changing = false
    @State private var viewing: ViewedFile?

    var body: some View {
        if let c = store.data.live(store.data.certificates).first(where: { $0.id == certificateID }) {
            let tint = PapersPalette.tint(c)
            Page {
                Card {
                    HStack(spacing: 8) {
                        IconBadge(symbol: FilledSymbol.of(PaperKind(rawValue: c.kind)?.symbol ?? "doc.text"), tint: tint, size: 40)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(Papers.shownTitle(c)).font(.headline).foregroundStyle(tint.color)
                            Text(store.name(of: c.diverID)).font(.subheadline).foregroundStyle(Look.quiet)
                        }
                    }
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                    .preference(key: CardTintKey.self, value: tint)
                    PapersValidity(cert: c)
                }
                if !c.fileIDs.isEmpty {
                    Card {
                        ForEach(Array(c.fileIDs.enumerated()), id: \.element) { i, id in
                            VStack(alignment: .leading, spacing: 4) {
                                Label(i == 0 ? "Front" : (i == 1 ? "Back" : "Picture \(i + 1)"), systemImage: "rectangle.portrait.fill").font(.footnote.weight(.semibold)).foregroundStyle(tint.color)
                                Button { viewing = ViewedFile(id: id) } label: { FileThumb(id: id, side: 300, wholeCard: true).frame(maxWidth: .infinity) }.buttonStyle(.plain)
                                Label("Tap to see it big.", systemImage: "hand.tap.fill").font(.footnote).foregroundStyle(tint.color)
                            }
                        }
                    }
                }
                Card {
                    Heading("Facts", symbol: "list.bullet")
                    FactGrid {
                        if !c.agency.isEmpty { Fact("Agency", c.agency) }
                        Fact("Kind", PaperKind(rawValue: c.kind)?.title ?? c.kind)
                        if !c.number.isEmpty { Fact("Number", c.number) }
                        if !c.issueDay.isEmpty { Fact("Given", Day.shown(c.issueDay)) }
                        if !c.expiryDay.isEmpty { Fact("Valid until", Day.shown(c.expiryDay)) }
                        if !c.place.isEmpty { Fact("Place", c.place) }
                        if !c.centre.isEmpty { Fact("Dive centre", c.centre) }
                        if let p = store.data.contact(c.instructorID) {
                            NavigationLink(value: Route.contact(p.id)) {
                                HStack(spacing: 4) { Fact("Signed by", p.name); Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Tint.magenta.color) }.frame(minHeight: 40)
                            }.buttonStyle(.plain)
                        } else if !c.instructor.isEmpty { Fact("Signed by", c.instructor) }
                        if let course = Papers.course(of: c, in: store.data) { Fact("Came from the course", course.title + (course.startDay.isEmpty ? "" : " " + Day.year(course.startDay))) }
                    }
                    if !c.notes.isEmpty { Text(c.notes).font(.subheadline) }
                }
                HStack(spacing: 6) {
                    Button { changing = true } label: { Label("Change", systemImage: "pencil") }.buttonStyle(MainButtonStyle()).accessibilityIdentifier("certificate.change")
                    Button { store.remove(c.id, in: \.certificates, undoWord: "Certificate"); dismiss() } label: { Label("Remove", systemImage: "minus.circle.fill").frame(maxWidth: .infinity, minHeight: 40) }
                        .buttonStyle(SmallButtonStyle()).part(.coral).accessibilityIdentifier("certificate.remove")
                }
            }
            .navigationTitle(Papers.shownTitle(c))
            .sheet(isPresented: $changing) { CertificateEditor(certificateID: c.id, diverID: c.diverID).part(Part.certificates.tint) }
            .sheet(item: $viewing) { v in FileViewer(id: v.id) }
        } else {
            Page { EmptyInvite(symbol: "person.text.rectangle", title: "This certificate is not in the logbook any more.") }
                .navigationTitle("Certificate")
        }
    }
}

// MARK: - Instructor career

struct CareerScreen: View {
    @EnvironmentObject var store: Store
    /// nil = closed; .some(nil) = a new entry; .some(id) = change that entry.
    @State private var editing: String??

    var body: some View {
        let who = store.me?.id ?? ""
        let data = store.data
        let t = Numbers.teaching(data, diverID: who)
        let byLevel = Papers.careerByLevel(data, diverID: who)
        let professional = Papers.ladders(data, diverID: who).first { $0.kind == .professional }?.steps ?? []
        let teachingDives = Papers.teachingDiveCount(data, diverID: who)
        Page {
            Button { editing = .some(nil) } label: { Label("Add to the career", systemImage: "plus") }.buttonStyle(MainButtonStyle()).accessibilityIdentifier("career.add")
            Card {
                FactGrid(minimum: 150) {
                    PapersStat(symbol: "person.3.fill", tint: .pink, figure: Num.grouped(t.students), name: t.students == 1 ? "student taught" : "students taught").accessibilityIdentifier("career.students")
                    PapersStat(symbol: "checkmark.seal.fill", tint: .marigold, figure: Num.grouped(t.certifications), name: t.certifications == 1 ? "certification issued" : "certifications issued").accessibilityIdentifier("career.certs")
                    PapersStat(symbol: "calendar", tint: .sky, figure: Num.grouped(t.years), name: t.years == 1 ? "year teaching" : "years teaching").accessibilityIdentifier("career.years")
                    if teachingDives > 0 { PapersStat(symbol: "water.waves", tint: .green, figure: Num.grouped(teachingDives), name: "teaching dives in the logbook") }
                }
                let places = Papers.placesWorked(data, diverID: who)
                if !places.isEmpty { Fact("Worked at", places.joined(separator: ", ")) }
            }
            Card {
                Heading("Instructor levels", symbol: "rosette")
                if professional.isEmpty { Label("Instructor ratings you add in Certificates appear here with their years.", systemImage: "graduationcap.fill").font(.footnote).foregroundStyle(Tint.magenta.color) }
                ForEach(Array(professional.enumerated()), id: \.element.id) { i, s in
                    let tint = PapersPalette.step(i + 5)
                    NavigationLink(value: Route.certificate(s.certificateID)) {
                        HStack(spacing: 8) {
                            PapersNumberBadge(number: i + 1, tint: tint, size: 38)
                            Text(s.title).font(.body.weight(.semibold))
                            if !s.year.isEmpty { Text(verbatim: s.year).font(.subheadline.weight(.semibold)).foregroundStyle(tint.color) }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(tint.color)
                        }
                        .frame(minHeight: 40).padding(.horizontal, 4)
                        .background(tint.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            if !byLevel.isEmpty { levelChart(byLevel) }
            timeline(who: who)
        }
        .toolbar { if !who.isEmpty { ToolbarItem(placement: .primaryAction) { PrintButton(.career(diverID: who)).labelStyle(.titleAndIcon) } } }
        .sheet(isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            CareerEditor(entryID: editing ?? nil, diverID: who).part(Part.career.tint)
        }
    }

    private func levelChart(_ byLevel: [Papers.LevelTotal]) -> some View {
        Card {
            Heading("Students by course level", symbol: "chart.bar")
            if let top = byLevel.first { Text("Most of your students took \(top.level): \(Num.grouped(top.students)).").font(.subheadline).foregroundStyle(Look.quiet) }
            Chart(Array(byLevel.enumerated()), id: \.element.level) { i, l in
                BarMark(x: .value("Students", l.students), y: .value("Course level", l.level))
                    .foregroundStyle(PapersPalette.step(i + 5).color)
                    .annotation(position: .trailing) { Text(Num.grouped(l.students)).font(.footnote.weight(.semibold)).foregroundStyle(PapersPalette.step(i + 5).color) }
            }
            .chartXAxis { AxisMarks { _ in AxisGridLine().foregroundStyle(Look.line); AxisValueLabel().foregroundStyle(Look.quiet) } }
            .chartYAxis { AxisMarks { _ in AxisValueLabel().foregroundStyle(Look.text) } }
            .frame(height: CGFloat(byLevel.count) * 36 + 30)
            .accessibilityIdentifier("career.chart")
        }
    }

    private func timeline(who: String) -> some View {
        let years = Papers.timeline(store.data, diverID: who)
        let totals = Dictionary(uniqueKeysWithValues: Papers.careerByYear(store.data, diverID: who).map { ($0.year, $0) })
        return VStack(alignment: .leading, spacing: 6) {
            if years.isEmpty {
                EmptyInvite(symbol: "graduationcap", title: "Add the years you taught: courses and how many students, where you worked, and the milestones.", button: "Add to the instructor years") { editing = .some(nil) }
            } else {
                Label("Tap an entry to change or remove it.", systemImage: "hand.tap.fill").font(.footnote).foregroundStyle(Tint.magenta.color)
            }
            ForEach(Array(years.enumerated()), id: \.element.year) { n, y in
                let tint = PapersPalette.step(n + 5)
                Card {
                    HStack(alignment: .center, spacing: 8) {
                        IconBadge(symbol: "calendar", tint: tint, size: 34)
                        Text(verbatim: y.year.isEmpty ? "Year not said" : y.year).font(.headline).foregroundStyle(tint.color)
                        if let t = totals[y.year] { Text("\(Num.count(t.students, "student", "students")), \(Num.grouped(t.certifications)) certified").font(.subheadline).foregroundStyle(Look.quiet) }
                    }
                    .preference(key: CardTintKey.self, value: tint)
                    ForEach(y.entries) { e in
                        Button { editing = .some(e.id) } label: { entryRow(e) }.buttonStyle(.plain)
                            .accessibilityIdentifier("career.entry.\(e.id)")
                    }
                }
            }
        }
    }

    private func entryRow(_ e: CareerEntry) -> some View {
        let badge: (String, Tint) = e.kind == "numbers" ? ("person.3.fill", .pink) : (e.kind == "post" ? ("building.2.fill", .periwinkle) : ("flag.fill", .marigold))
        return HStack(alignment: .center, spacing: 8) {
            IconBadge(symbol: badge.0, tint: badge.1, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                switch e.kind {
                case "numbers":
                    Text((e.level.isEmpty ? "Courses" : e.level) + " · \(Num.count(e.students, "student", "students")), \(Num.grouped(e.certifications)) certified").font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                case "post": Text("Worked at " + (e.title.isEmpty ? e.place : e.title)).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                default: Text(e.title).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                }
                let sub = [e.day.count > 4 ? Day.shown(e.day) : "", e.place].filter { !$0.isEmpty }.joined(separator: " · ")
                if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(badge.1.color) }
                if !e.text.isEmpty { Text(e.text).font(.footnote).foregroundStyle(Look.quiet).multilineTextAlignment(.leading) }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 40, alignment: .top).contentShape(Rectangle())
    }
}
