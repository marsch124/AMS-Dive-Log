import SwiftUI
import Charts
import DiveCore

// The "papers" lane: Certificates and Instructor career.

private enum PapersView: String, CaseIterable, Identifiable {
    case ladder, wall, list
    var id: String { rawValue }
    var title: String { switch self { case .ladder: "Ladder"; case .wall: "Wall"; case .list: "List" } }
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
                Picker("Whose", selection: Binding(get: { who }, set: { diverID = $0 })) {
                    ForEach(data.liveDivers) { d in Text(d.firstName).tag(d.id) }
                }
                .pickerStyle(.segmented).accessibilityIdentifier("papers.who")
            }
            Picker("View", selection: $view) { ForEach(PapersView.allCases) { v in Text(v.title).tag(v) } }
                .pickerStyle(.segmented).accessibilityIdentifier("papers.view")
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
        .toolbar { ToolbarItem(placement: .primaryAction) { PrintButton(.certificates(diverID: who)) } }
        .sheet(item: $sheet) { s in
            switch s {
            case .certificate(let id): CertificateEditor(certificateID: id, diverID: who)
            case .course(let id): CourseEditor(courseID: id, diverID: who)
            }
        }
        .onAppear { if RunMode.showKey == "certForm" { sheet = .certificate(nil) } }
    }

    private func wall(_ papers: [Certificate]) -> some View {
        let sorted = papers.sorted { (Papers.ladderKind(of: $0).rawValue, $0.issueDay, $0.id) < (Papers.ladderKind(of: $1).rawValue, $1.issueDay, $1.id) }
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
            ForEach(sorted) { c in
                NavigationLink(value: Route.certificate(c.id)) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let pic = frontPicture(c) {
                            FileThumb(id: pic, side: 150, wholeCard: true).frame(maxWidth: .infinity)
                        } else {
                            PapersDrawnCard(cert: c, who: store.name(of: c.diverID))
                        }
                        Text(Papers.shownTitle(c) + (Day.year(c.issueDay).isEmpty ? "" : " · " + Day.year(c.issueDay))).font(.footnote).foregroundStyle(Look.quiet).lineLimit(2).multilineTextAlignment(.leading)
                    }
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
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(g.papers) { c in
                        PapersRow(cert: c)
                        if c.id != g.papers.last?.id { Divider().overlay(Look.line) }
                    }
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
            if list.isEmpty { Text("Courses you took, with the teacher and the certificate they led to.").font(.footnote).foregroundStyle(Look.quiet) }
            ForEach(list) { c in
                VStack(alignment: .leading, spacing: 4) {
                    Divider().overlay(Look.line)
                    Text(c.title + (c.agency.isEmpty ? "" : " · " + c.agency)).font(.body)
                    Text(range(c)).font(.footnote).foregroundStyle(Look.quiet)
                    if !c.teacherID.isEmpty, let p = store.data.contact(c.teacherID) {
                        NavigationLink(value: Route.contact(p.id)) { Label("Teacher \(p.name)", systemImage: "person").font(.subheadline) }.frame(minHeight: 36)
                    } else if !c.teacher.isEmpty { Fact("Teacher", c.teacher) }
                    if !c.place.isEmpty { Fact("Place", c.place) }
                    if let cert = store.data.live(store.data.certificates).first(where: { $0.id == c.certificateID }) {
                        NavigationLink(value: Route.certificate(cert.id)) { Label("Led to \(Papers.shownTitle(cert))", systemImage: "person.text.rectangle").font(.subheadline) }.frame(minHeight: 36)
                    }
                    if !c.notes.isEmpty { Text(c.notes).font(.footnote).foregroundStyle(Look.quiet) }
                    HStack(spacing: 8) {
                        Button("Change") { sheet = .course(c.id) }.buttonStyle(SmallButtonStyle())
                        Button("Remove") { store.remove(c.id, in: \.courses, undoWord: "Course") }.buttonStyle(SmallButtonStyle())
                    }
                }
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
            Page {
                Card {
                    Heading(Papers.shownTitle(c), symbol: PaperKind(rawValue: c.kind)?.symbol)
                    Text(store.name(of: c.diverID)).font(.subheadline).foregroundStyle(Look.quiet)
                    PapersValidity(cert: c)
                }
                if !c.fileIDs.isEmpty {
                    Card {
                        ForEach(Array(c.fileIDs.enumerated()), id: \.element) { i, id in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(i == 0 ? "Front" : (i == 1 ? "Back" : "Picture \(i + 1)")).font(.footnote).foregroundStyle(Look.quiet)
                                Button { viewing = ViewedFile(id: id) } label: { FileThumb(id: id, side: 300, wholeCard: true).frame(maxWidth: .infinity) }.buttonStyle(.plain)
                                Text("Tap to see it big.").font(.footnote).foregroundStyle(Look.quiet)
                            }
                        }
                    }
                }
                Card {
                    Heading("Facts", symbol: "list.bullet")
                    if !c.agency.isEmpty { Fact("Agency", c.agency) }
                    Fact("Kind", PaperKind(rawValue: c.kind)?.title ?? c.kind)
                    if !c.number.isEmpty { Fact("Number", c.number) }
                    if !c.issueDay.isEmpty { Fact("Given", Day.shown(c.issueDay)) }
                    if !c.expiryDay.isEmpty { Fact("Valid until", Day.shown(c.expiryDay)) }
                    if !c.place.isEmpty { Fact("Place", c.place) }
                    if !c.centre.isEmpty { Fact("Dive centre", c.centre) }
                    if let p = store.data.contact(c.instructorID) {
                        NavigationLink(value: Route.contact(p.id)) { Label("Signed by \(p.name)", systemImage: "person").font(.subheadline) }.frame(minHeight: 44)
                    } else if !c.instructor.isEmpty { Fact("Signed by", c.instructor) }
                    if let course = Papers.course(of: c, in: store.data) { Fact("Came from the course", course.title + (course.startDay.isEmpty ? "" : " " + Day.year(course.startDay))) }
                    if !c.notes.isEmpty { Text(c.notes).font(.subheadline) }
                }
                HStack(spacing: 8) {
                    Button("Change") { changing = true }.buttonStyle(MainButtonStyle()).accessibilityIdentifier("certificate.change")
                    Button { store.remove(c.id, in: \.certificates, undoWord: "Certificate"); dismiss() } label: { Text("Remove").frame(maxWidth: .infinity, minHeight: 44) }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("certificate.remove")
                }
            }
            .sheet(isPresented: $changing) { CertificateEditor(certificateID: c.id, diverID: c.diverID) }
            .sheet(item: $viewing) { v in FileViewer(id: v.id) }
        } else {
            Page { EmptyInvite(symbol: "person.text.rectangle", title: "This certificate is not in the logbook any more.") }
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
            HStack {
                Heading("Instructor career", symbol: "graduationcap")
                Spacer()
                Button { editing = .some(nil) } label: { Label("Add", systemImage: "plus") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("career.add")
            }
            Card {
                bigNumber(t.students, t.students == 1 ? "student taught" : "students taught", id: "career.students")
                bigNumber(t.certifications, t.certifications == 1 ? "certification issued" : "certifications issued", id: "career.certs")
                bigNumber(t.years, t.years == 1 ? "year teaching" : "years teaching", id: "career.years")
                if teachingDives > 0 { Fact("Teaching dives in the logbook", Num.grouped(teachingDives)) }
                let places = Papers.placesWorked(data, diverID: who)
                if !places.isEmpty { Fact("Worked at", places.joined(separator: ", ")) }
            }
            Card {
                Heading("Instructor levels", symbol: "rosette")
                if professional.isEmpty { Text("Instructor ratings you add in Certificates appear here with their years.").font(.footnote).foregroundStyle(Look.quiet) }
                ForEach(professional) { s in
                    NavigationLink(value: Route.certificate(s.certificateID)) {
                        HStack(spacing: 8) {
                            Text(s.title).font(.body)
                            if !s.year.isEmpty { Text(verbatim: s.year).font(.subheadline).foregroundStyle(Look.quiet) }
                            Spacer(minLength: 0)
                        }.frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            if !byLevel.isEmpty { levelChart(byLevel) }
            timeline(who: who)
        }
        .toolbar { if !who.isEmpty { ToolbarItem(placement: .primaryAction) { PrintButton(.career(diverID: who)) } } }
        .sheet(isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            CareerEditor(entryID: editing ?? nil, diverID: who)
        }
    }

    private func bigNumber(_ n: Int, _ name: String, id: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(Num.grouped(n)).font(.title.weight(.semibold))
            Text(name).font(.headline).foregroundStyle(Look.quiet)
        }
        .accessibilityElement(children: .combine).accessibilityIdentifier(id)
    }

    private func levelChart(_ byLevel: [Papers.LevelTotal]) -> some View {
        Card {
            Heading("Students by course level", symbol: "chart.bar")
            if let top = byLevel.first { Text("Most of your students took \(top.level): \(Num.grouped(top.students)).").font(.subheadline).foregroundStyle(Look.quiet) }
            Chart(byLevel, id: \.level) { l in
                BarMark(x: .value("Students", l.students), y: .value("Course level", l.level))
                    .foregroundStyle(Look.quiet)
                    .annotation(position: .trailing) { Text(Num.grouped(l.students)).font(.footnote).foregroundStyle(Look.text) }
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
        return VStack(alignment: .leading, spacing: 10) {
            if years.isEmpty {
                EmptyInvite(symbol: "graduationcap", title: "Add the years you taught: courses and how many students, where you worked, and the milestones.", button: "Add to the instructor years") { editing = .some(nil) }
            } else {
                Text("Tap an entry to change or remove it.").font(.footnote).foregroundStyle(Look.quiet)
            }
            ForEach(years, id: \.year) { y in
                Card {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: y.year.isEmpty ? "Year not said" : y.year).font(.headline)
                        if let t = totals[y.year] { Text("\(Num.count(t.students, "student", "students")), \(Num.grouped(t.certifications)) certified").font(.subheadline).foregroundStyle(Look.quiet) }
                    }
                    ForEach(y.entries) { e in
                        Button { editing = .some(e.id) } label: { entryRow(e) }.buttonStyle(.plain)
                            .accessibilityIdentifier("career.entry.\(e.id)")
                    }
                }
            }
        }
    }

    private func entryRow(_ e: CareerEntry) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: e.kind == "numbers" ? "person.3" : (e.kind == "post" ? "building.2" : "flag")).foregroundStyle(Look.quiet).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                switch e.kind {
                case "numbers":
                    Text((e.level.isEmpty ? "Courses" : e.level) + " · \(Num.count(e.students, "student", "students")), \(Num.grouped(e.certifications)) certified").font(.body).multilineTextAlignment(.leading)
                case "post": Text("Worked at " + (e.title.isEmpty ? e.place : e.title)).font(.body).multilineTextAlignment(.leading)
                default: Text(e.title).font(.body).multilineTextAlignment(.leading)
                }
                let sub = [e.day.count > 4 ? Day.shown(e.day) : "", e.place].filter { !$0.isEmpty }.joined(separator: " · ")
                if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(Look.quiet) }
                if !e.text.isEmpty { Text(e.text).font(.footnote).foregroundStyle(Look.quiet).multilineTextAlignment(.leading) }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44, alignment: .top).contentShape(Rectangle())
    }
}
