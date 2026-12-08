import Foundation

struct WhatsNewGroup: Identifiable { let title: String; let lines: [String]; var id: String { title } }
struct WhatsNewVersion: Identifiable { let number: String; let date: String; let groups: [WhatsNewGroup]; var id: String { number } }

/// Every version, newest first.
enum WhatsNewList {
    static let versions: [WhatsNewVersion] = [
        WhatsNewVersion(number: "0.9", date: "8 December 2026", groups: [
            WhatsNewGroup(title: "New", lines: [
                "Equipment has a new sign: a drawn picture of a dive tank, a dive light and a dive computer. Before, it was a pressure gauge, which looked like a car speedometer. Service keeps the wrench.",
                "A \"Book to read\" on a Highlight (a PDF book or a map, for example a scanned cave map) has new tools under its page. \"Turn left\" and \"Turn right\" turn the page a quarter.",
                "\"Adjust\" opens a page with Cancel and Save. Drag the corners of a frame to crop the page, which cuts away the edges.",
                "On the same page, two sliders: \"Brighter\" and \"Contrast\". They make faint pencil lines stand out. \"Back to the original\" puts the page back as it was.",
                "Zoom with a pinch, or with the buttons \"Zoom in\", \"Zoom out\" and \"Fit\". When zoomed, drag the page to move around.",
                "The page box can be made taller or lower: drag the grip under it. The height is remembered on that device. Before, the box had one fixed height.",
                "The turn, the crop and the light are kept for each page, and they show on every device. The scanned file itself never changes. \"Read it big\" shows the page with the same turn, crop and light, full screen.",
                "A dive's page now has three signature pictures at the top, made from the first three photos. Before, there were two. On the iPhone they show as a row of small squares under the place name. On the Mac and iPad they sit beside it, and each empty one is a dashed box \"Drag photos here\".",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "Highlights: six new lines about the book tools (turn, adjust and crop, brighter and contrast, zoom, taller box, kept per page). They stand after the numbered lines.",
                "A dive's page: the first line now says three photos, not two.",
                "Equipment: the line now names the new sign (tank, light and computer).",
                "Signs in this app: the gauge line is now the tank, light and computer sign = Equipment.",
            ]),
        ]),
        WhatsNewVersion(number: "0.8", date: "8 December 2026", groups: [
            WhatsNewGroup(title: "New", lines: [
                "The \"Projects\" tile on the board now also names the project you dived last. Under the line \"28 of 33 dives on the map\" it says, for example, \"Last: Box Ek \u{00B7} 2016\": the project's name and the year of its newest dive. Before, the tile had only the one line.",
                "The last project is the one whose newest dive is the most recent. Dives without a day do not count. A project with no dive that has a day gives no \"Last\" line.",
                "On a project's page, in the list \"Dives on the map\" under the map, a place name (the name written on the map at a pin, for example \"Blue Hall\") is now a button. Before, it was only text.",
                "A tap on the place name opens a rose panel \"Dives in this place\" right under that name. It lists every dive of this project at this place, the oldest first. Each dive is a row, and a tap on it opens the dive.",
                "Pins with the same place name count together. It does not matter whether the name is written in big or small letters, or has a space at the start or the end.",
                "A second tap on the name, or \"Close\", puts the panel away. A pin without a name (\"Pin 3\") has no button, because it has no place to look up.",
                "In the pin panel under the map (the one a tap on a numbered pin opens), each dive's picture now shows all the photos of that dive. Swipe sideways to go from one photo to the next. Videos are not shown there. Before, only the first photo showed.",
                "When a dive has more than one photo, a small count such as \"1 of 3\" sits on the photo. With one photo there is no count. A tap on the dive still opens it.",
                "On the Mac, where a mouse cannot swipe, two small arrows on the photo go to the photo before and the next one.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "The board: the line about the Projects tile now also says it names the project you dived last, with its year.",
                "Highlights: the project page picture is new (pin panel with \"1 of 3\" and \"Dives in this place\" open); the pin panel and the place names now have a line each, so the picture has 5 numbered circles instead of 4.",
                "Signs in this app: the pin with a yellow ring now says its panel shows the dives' photos to swipe through. No new sign, no new colour.",
                "The words under the map now also say: swipe through the photos, and tap a place name for every dive there.",
            ]),
        ]),
        WhatsNewVersion(number: "0.7", date: "8 December 2026", groups: [
            WhatsNewGroup(title: "New", lines: [
                "Tap a numbered pin on a project's map and a small rose panel opens right under the map. It says the pin's number and place, then shows each of the pin's dives side by side: the dive's first photo (120 points big), its day and its place. A dive without a photo shows the water sign in the same size. Before, a tap on a pin only made it bigger and lifted its dives in the list below.",
                "A tap on a dive in the panel opens that dive.",
                "\"Close\" in the panel, or a tap on the same pin again, puts the panel away. The pin still grows a yellow ring while its panel is open.",
                "The hint under the map now says \"Tap a numbered pin to see its dives with a photo.\"",
                "A new \"Projects\" tile on the board. Its figure is the number of your projects (the highlights of the kind \"Explorations and maps\"), and its line says, for example, \"28 of 33 dives on the map\" (a dive that is in two projects counts once). A tap opens Highlights.",
                "The Projects tile shows only when you have at least one project. Like every tile, it can be moved by drag and hidden in Settings.",
            ]),
            WhatsNewGroup(title: "Changed", lines: [
                "All the pictures in How it works are taken again, now with the faint water background behind the cards. In 0.6 only the Highlights pictures had it.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "The board: one new line about the Projects tile.",
                "Highlights: the line about tapping a pin now says it shows the pin's dives with a photo, and that Close puts the panel away.",
                "Signs in this app: the words of the rose pin and of the pin with the yellow ring now mention the photo panel (no new sign, no new colour).",
            ]),
        ]),
        WhatsNewVersion(number: "0.6", date: "8 December 2026", groups: [
            WhatsNewGroup(title: "New", lines: [
                "A water background: every page now has a faint picture of deep water behind the cards. It shows soft light patterns from the sun on the water, the surface shimmering at the top, and a few small bubbles. Before, the page was plain deep blue.",
                "The cards stay solid on top, so everything reads as before. The side list on the Mac and iPad has the same background. The forms where you change something keep the plain deep blue.",
                "Highlights has a \"Projects\" shelf. Every exploration stands first, under the heading \"Projects · 3\" (the number of projects). The other stories follow under \"Stories · 5\". Before, all stories stood in one grid.",
                "A project's card now also says how many dives it has (\"14 dives\") and how many of them are on its map (\"12 on the map\", with a rose pin mark).",
                "A project's page: the first map now shows the project's dives as numbered rose pins. Dives at the same spot share one pin. The pins are numbered in the order of their first dive.",
                "Below the map, \"Dives on the map\" lists each pin: its number, the place name written on the map, and how many dives it holds, with the dives under it.",
                "\"Not on the map yet\" lists the dives that have no pin.",
                "Tap a pin: it grows and gets a yellow ring, and its dives stand out in the list below. Tap it again to let go.",
                "Every dive in the list has a button: \"Move\" when it is on the map, \"Place\" when it is not. A bar then says \"Tap the map where this dive was\" with \"Take off the map\" and \"Cancel\", and the map gets a rose frame. A tap on the map puts the pin there. Escape is Cancel on the Mac.",
                "A pin moved only a little keeps its place name. A pin moved further loses it and shows \"Pin 4\" (its number) until you name the place.",
                "Tapping the map elsewhere still opens it big, to pinch, drag or double-tap to zoom, as before.",
                "Where a dive sits is kept in two lines of the dive's details (\"Map spot\" and \"Map place\"). The dive's page and the Change dive form do not show them, and older copies of the app keep them when they save.",
            ]),
            WhatsNewGroup(title: "Changed", lines: [
                "The first map of a project is now one card with its dives. Its heading is still \"Map to zoom into\". Further maps show in their own card called \"More maps\".",
                "When a project has a map, the separate list \"The project's dives\" is gone: all the dives are under the map, on a pin or under \"Not on the map yet\". A project without a map still shows the list.",
            ]),
            WhatsNewGroup(title: "New in your logbook (data)", lines: [
                "More projects were added as highlights, and the dives of the projects were put on their maps.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "The board: one new line about the water background.",
                "Highlights: new lines about the Projects shelf, the pins, Move and Place, and \"Not on the map yet\".",
                "Signs in this app: three new signs (the rose numbered pin, the pin with a yellow ring, the rose frame round the map).",
            ]),
        ]),
        WhatsNewVersion(number: "0.5.3", date: "8 December 2026", groups: [
            WhatsNewGroup(title: "New", lines: [
                "Signature pictures: the top band of a dive now shows the place on the water's colour, with the first two photos as two square pictures on the right. A tap on one shows it bigger. Before, the first photo filled the whole band behind the place name (200 high) and there was no second picture.",
                "On the Mac and iPad, a place without a picture shows a dashed box \"Drag photos here\".",
                "In the Photos card, right-click a photo (Mac) or press and hold it (iPhone and iPad) and choose \"Make it a signature picture\": it moves to the front. Videos are never signature pictures.",
                "Drag and drop: on an open dive (Mac and iPad) drag photos or videos from the Photos app or the Finder onto the page. A magenta frame says \"Let go to add them to this dive\". They are added after the photos already there, each photo keeps the day it was taken, and a message says how many were added.",
                "Videos: Change > \"Photos and videos\" now picks videos too, and dropped videos work too. The card on a dive's page is now called \"Photos, videos and sketches\" (before: \"Photos and sketches\") and has a player for each video. A video's small picture shows its first moment. Videos are kept in the same list as photos, with no new field, so older versions of the app keep them.",
                "Buddy signature and comment: a panel is now always on a dive's page. Before, the Signatures panel showed only once a signature existed, and signing was only possible inside Change after adding the panel.",
                "The panel has the violet main button \"Let your buddy sign\", then \"Comment by hand\" (Apple Pencil or finger) and \"Type a comment\" (keyboard; save it empty to remove it).",
                "A typed comment shows under \"Comment from your buddy\"; a handwritten one under \"Comment written by hand\".",
            ]),
            WhatsNewGroup(title: "Changed", lines: [
                "Equipment's sign is now a pressure gauge. Before, it was a wrench and a screwdriver, which looked like tools. Service keeps the wrench.",
            ]),
            WhatsNewGroup(title: "Fixed", lines: [
                "The Mac app went slow, and for a while did not answer clicks, after \"Make a copy\" or after an import. Settings showed \"Reading …\" beside the safety copies for a long time. This is fixed.",
                "Cause 1: every message from iCloud about your logbook file (progress of an upload, then \"uploaded\"; each one arrived twice) made the app read the whole logbook again (about 1,400 dives) and redraw every screen, even when nothing had changed, and also after the app's own saves.",
                "Now the app reads the logbook again only when the file really changed, which means another device saved it. Before, it read it on every message.",
                "Now the app waits until a burst of iCloud messages is over (0.7 seconds after the last one) and then looks once. Before, a burst meant many reads, one after the other.",
                "Now a screen is redrawn only when something really changed. Before, it was redrawn after every read, even when the logbook was the same.",
                "Cause 2: the Safety copies list in Settings read every copy again each time the list changed. Each copy is a whole logbook, and there were 47 copies.",
                "Now the list reads only the copies it shows: 8 at first, all 47 after \"Show all\". Before, it read all 47 at once.",
                "Now each copy is read only once while the app is open; when you look again, the answer is already there. Before, every look read it again.",
                "Nothing about your data changed: no dive, copy or file was touched, and the safety copies are the same.",
            ]),
            WhatsNewGroup(title: "New in your logbook (data, brought in with an import file)", lines: [
                "The first highlight is in: \"Box Ek cave map\", the underwater cave map you made with Anna in 2013.",
                "Its page holds the map to zoom into, the book, and the project journal.",
                "You find it on the board under Highlights.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "Settings: the line about daily copies now says the list shows 8 copies, with what each holds (dives, dive sites) beside it.",
                "A dive's page: the first line now tells about the signature pictures and dragging; the last line mentions \"Let your buddy sign\". Equipment's line names the pressure gauge.",
                "Signs in this app: four new signs (pressure gauge, dashed box, magenta frame, violet signature button).",
            ]),
        ]),
        WhatsNewVersion(number: "0.5.2", date: "8 December 2026", groups: [
            WhatsNewGroup(title: "New", lines: [
                "Every part now has a \"How it works\" button in its top bar (a question mark in a circle; on the Mac with the words). It opens the guide right at that part, for example Old logbooks opens at \"Old logbooks\". Before, the guide was only in Settings and always started at the top.",
                "15 parts have the button: every part except Settings. Settings keeps its own \"How it works\" row, which still opens the guide at the top.",
                "The guide opened from a part has a Done button to close it.",
                "On a dive that both divers logged, the names under \"Dived together\" are now buttons, in the colours of each diver's side (violet and pink). A tap on a name jumps down to what that diver logged on the Dive card. Before, the names were plain words.",
                "A line under the names says what a tap does.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "Signs in this app: new sign for the question mark in a circle.",
                "A dive's page and Settings say what the new buttons do.",
            ]),
        ]),
        WhatsNewVersion(number: "0.5.1", date: "8 December 2026", groups: [
            WhatsNewGroup(title: "Fixed", lines: [
                "A dive that both you and your partner logged, with no buddy written, said \"Nobody written.\" under Team. It now says \"Dived together\" with both first names.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "Every line of every part now has its own numbered circle on a picture. Before, 14 parts with a picture had lines without a number, and \"More ways to log\" had no picture at all.",
                "Parts that one picture could not cover now show a second picture beside the first: A dive's page, Old logbooks, Freediving, Personal bests and plans, Equipment, Planning, Due soon, Numbers, Settings and Logging a scuba dive. The numbers go on from the first picture to the second.",
                "A tap on either picture shows that picture bigger.",
                "26 circles that sat on top of words or buttons now sit beside them, so you can read what they point at (for example the Save button in Logging a scuba dive, the Wall button in Certificates, the date in Trips).",
                "\"More ways to log\" has a real picture again: the Photos and sketches card and the Star and more card of a dive, with five numbered circles.",
                "Lines that belonged together are now one line, so the guide is shorter: for example Old logbooks went from 9 lines to 8, Personal bests from 8 to 5, Medical from 4 to 2, Import from 10 to 4.",
                "Certificates: the line about grouping now matches the screen: four ladders (Diver levels, Professional levels, Technical, Freediving). The old line named three groups that the screen does not use.",
                "Old logbooks: the circles moved beside the words instead of on top of them; the Mac keys now say which key does what.",
                "The detailed import rules (the files folder, Join or Make new dive, only empty fields, a file that says a dive is gone, a changed file read again) moved to the written spec.",
            ]),
        ]),
        WhatsNewVersion(number: "0.5", date: "8 December 2026", groups: [
            WhatsNewGroup(title: "Dives with both divers", lines: [
                "A dive that holds both your and your partner's logbook entries now shows both old logbook pages, one under the other. Before, only the first diver's page showed.",
                "The second page is named with whose page it is (\"Page 13 · Anna's page\"), and the heading says \"Logbook pages\" when there are two.",
                "Team now shows the buddies as they were written on the old pages (\"Buddy as written\"), instead of \"Nobody written.\" Those lines left More details, so they show once.",
                "More details no longer shows when its only lines were the written buddies.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "Every guide picture now has numbered circles that match its lines.",
                "The widget part has its own picture.",
                "The \"More ways to log\" part lost its picture: it showed the logbook list instead. A real one comes later.",
            ]),
            WhatsNewGroup(title: "Your logbook (data, brought in with an import file)", lines: [
                "133 joined dives got the partner's own logbook page.",
                "Dive 698 had the time in of dive 700 (16:03); now 698 = 12:44 and 700 = 16:03 with 12 °C.",
                "Dive 813 is at \"Vadstena, Vättern\" (was \"Vadstena\"); dives 963 and 964 are at \"Färjan t. Gozo, Malta\" (was \"Malta\").",
                "60 detail lines that said \"(was …)\" with the same day now say \"(already so)\"; 4 partner copies that repeated a line word for word are gone.",
            ]),
        ]),
        WhatsNewVersion(number: "0.4", date: "7 December 2026", groups: [
            WhatsNewGroup(title: "Fixed", lines: [
                "Import › Look in the folder no longer lists every file twice when you press it again while the app is still reading the folder.",
                "A press during a look now waits and looks once more right afterwards, so the newest files still show.",
                "A file read again replaces its own row in the same place instead of getting a second row with a second Import button.",
                "A file in the Import folder that you also pick with Choose a file… shows once, not twice.",
            ]),
        ]),
        WhatsNewVersion(number: "0.3", date: "7 December 2026", groups: [
            WhatsNewGroup(title: "Import", lines: [
                "An import file can now say that a dive is gone, for example when two dives turned out to be the same dive and were joined into one.",
                "Such a dive is removed only if it came in from an import and was never changed by you; a dive you typed or edited always stays.",
                "The line under a file says how many will be removed (\"2 to remove\"), and the summary afterwards counts them too.",
                "A removed dive can be brought back from a safety copy, like any other removal.",
            ]),
            WhatsNewGroup(title: "Fixed", lines: [
                "Import › Look in the folder now reads a file again when it changed since it was listed, instead of showing its first version.",
            ]),
        ]),
        WhatsNewVersion(number: "0.2", date: "7 December 2026", groups: [
            WhatsNewGroup(title: "Import", lines: [
                "Import now brings scans and pictures too: old logbooks as PDFs and certificate pictures come in with their entries.",
                "Scans are moved into the app's iCloud folder, not copied, so a big logbook is stored only once.",
                "Certificates, courses, plans, competitions and old logbooks from a file now go to you or your partner, like dives already did.",
                "Import waits until your logbook is started, so nothing can arrive without a diver.",
                "Scans still in iCloud are brought down first; a line shows while they move, and the Import button waits.",
                "Without a partner in your logbook, the partner's papers in a file are left out instead of arriving without a name.",
                "A scan missing from the folder is counted as skipped, so the summary always tells the truth.",
            ]),
            WhatsNewGroup(title: "Fixed", lines: [
                "A dive typed from an old logbook keeps that book's own number when you pick the water first.",
            ]),
        ]),
        WhatsNewVersion(number: "0.1", date: "7 December 2026", groups: [
            WhatsNewGroup(title: "The whole app, first version", lines: [
                "AMS Dive Log is new: a logbook for scuba diving and freediving on iPhone, iPad and Mac.",
                "The page is always deep blue; everything on it is in strong, full colour.",
                "Your data lives in iCloud and syncs between your devices; every device also keeps its own full copy.",
            ]),
            WhatsNewGroup(title: "The look", lines: [
                "Full colour: every part of the app has its own colour, on its tile, its headings, its buttons and its cards.",
                "A large icon for every field and every fact: food, temperature, feeling, waves, breath and so on, each in its own colour.",
                "These colours are decoration. The round dot still means the water of a dive, and the golden star, \"To check\", \"Overdue\" and \"Private\" keep one meaning each; see \"Signs in this app\".",
                "How complete a dive is shows as a small battery (a quarter, half or full), so no other round dot competes with the water dot.",
                "Air use is worked out only when a cylinder has both a start and an end pressure; a missing end pressure reads \"from 200 bar\".",
                "Tighter pages: less padding, so more fits on the screen.",
                "Numbers and records have big coloured figures, coloured charts and numbered top lists.",
                "Settings, Print or share and Import start every row with a large coloured icon.",
            ]),
            WhatsNewGroup(title: "The board", lines: [
                "One full-colour tile for each part; press and hold a tile and drag to put them in your order.",
                "Settings can hide tiles you do not use.",
                "\"On this day\" shows dives from earlier years on this day.",
                "Two big buttons: Log a dive (royal blue) and Log freediving (pink).",
                "iPad and Mac show the parts in a list at the side.",
            ]),
            WhatsNewGroup(title: "Scuba dives", lines: [
                "Log a dive with panels that open for what the dive was (decompression, trimix, nitrox, wreck, cave or mine, night, drift, boat, liveaboard, teaching, photo, altitude, drysuit).",
                "A new dive starts from your last dive in the same water.",
                "Two divers in one form: the second diver's depth, time, stops and gas are copied from the first.",
                "Calculated lines: MOD, pO2, END, air use and OTU, each marked \"calculated\"; air use can be typed over.",
                "Golden stars for round numbers, firsts and the ones you set by hand.",
                "How complete a dive is: only a number or date, basic, or full.",
                "\"To check\" marks a best guess; press Checked when you have looked.",
                "Wet notes: photograph the page and the phone reads it into empty fields.",
                "Photos from the day, a sketch by finger or pencil, and signatures of others.",
                "Near miss and \"Unwell after the dive\" notes, kept private.",
                "Search, filter by water and tick, and a list grouped by year.",
            ]),
            WhatsNewGroup(title: "Old logbooks", lines: [
                "Add a scanned logbook as a PDF and type its dives beside the page.",
                "Mark pages done, jump to the next page not done, and keep a list of dives to check.",
            ]),
            WhatsNewGroup(title: "Freediving", lines: [
                "Sessions of four kinds with nine disciplines and a readiness note.",
                "Personal bests in three lists: every dive, clean training and competition.",
                "Competitions with your role, rules and points.",
                "Training plans by week and day, with \"Log this session\".",
                "A calm reminder to look back after a blackout or loss of motor control.",
            ]),
            WhatsNewGroup(title: "Stories and people", lines: [
                "Highlights with a map, a book, a journal, photos and links; stars join them by themselves.",
                "Dive sites on a list and a map; the pins show the water.",
                "Sea life, people and trips.",
            ]),
            WhatsNewGroup(title: "Papers and career", lines: [
                "Certificates on four ladders, as a ladder, a wall or a list.",
                "Courses taken, with teacher and the certificate they led to.",
                "Instructor career with students, certifications, years and a timeline.",
            ]),
            WhatsNewGroup(title: "Equipment, planning and due dates", lines: [
                "Equipment with next service, visual and hydro days, retire, and service notes.",
                "Dive plans, gas plans, checklists, a schedule, a charging list, after-dive to-dos and two templates.",
                "Due soon: overdue, the next 60 days and later, with reminders on this device.",
            ]),
            WhatsNewGroup(title: "Numbers, print and medical", lines: [
                "Numbers and records with calm sentences and charts: by water, each bar has the colour of its water.",
                "Print or share a dive, a highlight, a site, certificates and the instructor record as a PDF.",
                "Emergency card always open; medical notes locked with the device's unlock.",
            ]),
            WhatsNewGroup(title: "Import", lines: [
                "Record files, dive computer files (UDDF and Shearwater CSV) and AMS Apnea sessions.",
                "A list of earlier imports.",
            ]),
            WhatsNewGroup(title: "Safety", lines: [
                "A safety copy every day (the last 60 are kept), a copy before putting back, and a proof that a copy can be read.",
                "A change log of who changed what and when.",
                "A removed record keeps its content for 30 days, then only an empty trace stays.",
                "A device with an older app stays read-only until it is updated.",
            ]),
            WhatsNewGroup(title: "On the Mac and iPhone", lines: [
                "Keys on the Mac, with Shift-Command-? showing all of them.",
                "A Log a dive button for the iPhone's home screen and lock screen.",
                "How it works and What's new, both here in Settings.",
            ]),
        ]),
    ]
}
