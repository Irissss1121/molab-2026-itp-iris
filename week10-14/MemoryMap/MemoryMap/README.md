# Memory Map

Memory Map is a personal map of how I felt in different places. A pin opens a postcard with my photo on the front and my mood and words on the back. If someone was there with me, I can invite them to write the other half.

I built the Week 11 prototype in the existing Week 10 project and kept developing it for my Final.

[Development workflow and prompts](#my-development-workflow-and-ai-use) · [Sample postcards](#try-the-sample-postcards) · [Final demo with a remote friend](#final-demo-with-a-remote-friend)

## Try the app

1. Open **week10-14/MemoryMap/MemoryMap.xcodeproj** in Xcode, select an iPhone simulator, and press Run.
2. On a fresh install, open **Map** and tap the curious face at Doyers Street. Tap **Turn over** to read the note beside the postmark. From **Home**, swipe through recent cards or choose **View all** to search the archive.
3. Tap **+** to write. Confirm a place name and pin, choose a mood, and add a photo or note. If the simulator has no location, choose a spot on the map. To test the photo library, drag a picture from Finder into the simulator first. To take a new photo, use an iPhone.

## My development workflow and AI use

I used ChatGPT to plan the first prototype and Codex to write, explain, and revise the SwiftUI code in my course repo. I made the design decisions by trying each version in the iPhone simulator. After I dropped my first pin, I wanted to know what I could put inside it. Later, I noticed that Journal showed me cards I had just seen on Home. The prompts below follow those decisions from the first map to the final sharing demo.

[1. Map prototype](#round-1--getting-one-memory-onto-a-map) · [2. Photo postcards](#round-2--turning-a-diary-entry-into-a-postcard) · [3. Mood and visual design](#round-3--finding-the-visual-style-and-navigation) · [4. Home and shared cards](#round-4--home-the-archive-and-writing-with-a-friend) · [5. Simulator fixes](#round-5--fixes-i-found-by-using-the-simulator) · [6. Remote invitations](#round-6--making-the-final-demo-work-for-a-remote-friend)

### Round 1 — Getting one memory onto a map

#### Build the Week 11 prototype

**Prompt**

> Help me build a beginner-friendly SwiftUI prototype called Memory Map in my existing course repo. Reuse the project at `week10/MemoryMap`. Show a MapKit map, request my current location with Core Location, and give me an Add Memory button that drops a pin where I am. Store the coordinates and date, with fields for a mood and a note. Keep this first version local and simple. Leave Firebase, photos, and custom stickers for later. Explain how I can run it in Xcode.

**Result.** I could see my position on the map and save a dated memory on the device with SwiftData.

#### Get Add Memory working in the simulator

**Prompt**

> In Memory Map I can drag the map, but I can’t tap Add Memory. Check the running simulator and trace what has to happen before the button becomes available. Show me how to test it with a simulated location and confirm that the pin lands there.

**Result.** The map could scroll before Core Location had a coordinate. Giving the simulator a test location let me add the pin.

#### Give the pin something to remember

**Prompt**

> When I tap Add Memory, all I get is a pin. Let me choose a mood and write a short note for that place. I want to tap the pin later, read what I wrote, and edit it. Check that my words are still there after I close and reopen the app.

**Result.** A saved pin opened a readable, editable entry. Restarting the app kept the note.

#### Make the prototype understandable in Xcode

**Prompt**

> Add short English `//` comments to the parts of Memory Map that request my location, create a memory, and save it. In the project README, explain in English how I used ChatGPT and Codex, and include the prompt so I can talk through the project in class.

**Result.** I could follow a tap from the button to the saved record and explain where AI contributed.

#### Keep the README with this project

**Prompt**

> Put the English Memory Map README with the app files so I can open it in Xcode, like in my earlier weekly projects. Keep the Week 11 notes in that one file. I want the outer project folder on GitHub to open to the usual file list and the course repo homepage to contain the course information.

**Result.** This README lives beside the Swift files. The outer project folder contains the Xcode project, the app folder, and the sharing tools.

### Round 2 — Turning a diary entry into a postcard

#### Make it an app I can enter right away

**Prompt**

> Turn the Memory Map prototype into an app I can try from start to finish. Give it a welcoming entry point and a way to find my memories again. Let me go straight in without creating an account. Open the result in the simulator so I can review the design before we submit it.

**Result.** I could try the whole experience without signing in. In the final layout, Home opens first and its info button brings up the introduction.

#### Use my own photos

**Prompt**

> The landscape illustration doesn’t feel like my memory of a place. When I’m somewhere I like, let me take a photo or choose one from my photo library, then write how I feel and what I want to remember. Use my picture as the cover of that place’s postcard.

**Result.** The editor gained camera and photo-library controls. The first photo becomes the cover, and I can keep several photos from the same visit.

#### Let me explore the diary through its pins

**Prompt**

> I want Memory Map to feel like a map combined with a personal diary. Try starting from the map. When I tap a pin, show the photo and mood from that visit. If I’ve written there more than once, let me find those other visits at the same spot.

**Result.** I could move between visits at one place. I kept this interaction on the Map tab when I later chose Home as the starting screen.

#### Preview several places before judging the design

**Prompt**

> Put a few example postcards in my simulator. Choose different places, photos, moods, and notes for them. I want to tap several pins in a row and see whether each place feels different before I decide what to change about the UI.

**Result.** I could compare a curious walk on Doyers Street with a wistful stop by the water. That made the photos, moods, and card layout easier to judge together.

#### Give the postcard two sides

**Prompt**

> Opening a pin in Memory Map still feels like opening a regular diary page. Make it a postcard I can turn over. Put the photo on the front and the place, date, mood, and note on the back. Let me tap it to flip it in either direction and try the motion in the simulator.

**Result.** I could see the photo first and turn the same card over to read the memory. **Turn over** also gives the gesture a visible control.

#### Make the date and place a postmark

**Prompt**

> Keep the flipping effect, but redesign the back of the postcard. Put the date and location together as a postmark. Give the words I wrote their own space and soften the colors so the back feels like something I could actually write on.

**Result.** The message has room to run across the back. A small postmark groups the place and date beneath it.

### Round 3 — Finding the visual style and navigation

#### Start from Home and keep common actions close

**Prompt**

> Give Memory Map a Home screen that I enter first. I still want the map to be easy to reach and a quick way to write when something happens. Put the common actions in a bottom bar and let me switch between them in the simulator.

**Result.** Home became the starting point. The final bottom bar gives me Home, Map, and a plus button to write.

#### Give the bottom bar a glass finish

**Prompt**

> Use the app references I shared for Memory Map. I especially like the floating translucent bar in the reflection app and the way the photo cards stand out in the other examples. Give the bottom navigation that glass finish and keep the selected control easy to recognize over a photo or map.

**Result.** A floating glass bar sits over the content, with a visible selection behind the active icon.

#### Unify the corners and enlarge the controls

**Prompt**

> The corners in Memory Map look inconsistent, and the bottom bar feels small. Use the same rounded shape for cards and related controls, then make the bottom buttons larger and comfortable to tap with one hand. Keep enough space to read the postcard above them.

**Result.** The cards and editor controls share a corner shape, and the navigation icons have larger tap areas.

#### Make emotions visible on the map

**Prompt**

> Mood is the point of my map. Add a face to each mood choice and carry the same face onto the pin and postcard. When I open the map, I want to tell where I felt happy or sad before I tap anything. Also let me describe a mood in my own words.

**Result.** The emoji I choose follows the memory from the editor to the map. Several visits at the same spot can show two different faces on one pin.

#### Move away from the vintage palette

**Prompt**

> The cream and green combination makes Memory Map feel too vintage. Show me a more modern direction with a lighter neutral background and dark, readable type. I want the photographs to supply most of the color. Let me compare the look before applying it across the app.

**Result.** I chose neutral surfaces and dark type for the light appearance. Street photos and mood colors now stand out against the page.

#### Make the neutral design more playful

**Prompt**

> The new colors are closer, but I still want Memory Map to feel a little more playful. Try turning the mood faces into small colored stickers. Let a sticker sit over the edge of its photo, and use the same visual language for the mood picker and map pins.

**Result.** A colored sticker overlaps the photo edge. Even a custom mood like “Curious” can have its own expression.

### Round 4 — Home, the archive, and writing with a friend

#### Remove the duplicate collection from Home

**Prompt**

> With Recent postcards and My collection on the Memory Map homepage, I see the same entries twice. Remove My collection from below the featured card and give the recent postcard stack the central space on Home.

**Result.** Home gives the featured postcard enough room to see both its photograph and its title.

#### Find a purpose beyond another Journal tab

**Prompt**

> The Journal tab feels like another way to look at cards I can already open on Home and Map. Suggest a few genuinely different things someone could do with a place and a mood. If an idea only rearranges the same entries, I’d rather keep three bottom controls. Let me choose the feature before you build it.

**Decision.** I chose writing a card with a friend. I liked the idea that two people who had lunch together might remember different parts of it.

#### Let a friend write the other half

**Prompt**

> Build a two-person postcard in Memory Map. If a friend and I eat at the same place, I want to write my half and invite them to add theirs. Also let me invite them first and write my part later. Keep both people’s moods and messages on the back of one postcard at the same pin.

**Result.** A shared card has room for one friend’s reply, and I can return to edit my own half.

#### Try the invitation in a browser

**Prompt**

> Give me a working local demo of the invitation. Let me send a link for one postcard, open it as the friend in a browser, and enter a name, mood, and message without installing the app. Then show me where that reply appears in Memory Map.

**Result.** A small Python service stores the shared card and serves the guest form. The app retrieves the reply and shows it on the back. My other journal entries stay on my device.

#### Give the whole collection a View all page

**Prompt**

> Imagine I have a hundred postcards in Memory Map. Keep only the five most recent ones on Home and add a View all button beside Recent postcards. Open a searchable list where I can find an older card by place or by something I wrote and tap it to read it.

**Result.** **View all** opens the archive, grouped by month. Older cards stay reachable as the collection grows.

#### Show that there is another card behind the first one

**Prompt**

> Make the recent postcards on Home look like a small stack. Show the edges of the next two cards behind the front photo. Let me swipe the stack, remove the mood-switching tabs underneath it, and keep a tap on the front card opening that exact postcard.

**Result.** The visible edges suggest a swipe. I can browse the cards directly without choosing a mood filter first.

#### Make the main Home button start a memory

**Prompt**

> Change the main button under Recent postcards. I can already reach the map from the bottom bar, so use this button to ask how I’m feeling and take me straight into writing a new postcard.

**Result.** **How are you feeling?** opens the editor. **View all** stays beside the section heading for browsing.

#### Include the examples in a fresh download

**Prompt**

> Bundle the example postcards with Memory Map so my teacher gets the same experience on a fresh install. Include the photos, places, and moods, and show their pins as soon as the teacher opens Map. Keep an existing journal intact and make sure a deleted sample stays deleted after relaunch.

**Result.** A fresh journal starts with four New York postcards. The photos and fictional entries ship with the app.

### Round 5 — Fixes I found by using the simulator

#### Keep swiping past the last card

**Prompt**

> When I swipe to the last recent postcard on Home, the stack stops. Make the available cards loop in both directions, up to five cards. Swiping forward from the last one should show the first, and swiping back from the first should show the last. Check that tapping after either wrap opens the card I see.

**Result.** I can keep swiping through the stack. Swiping past either end brings a familiar photo back to the front, where I can tap to open it.

#### Make the writing screen easier to scan

**Prompt**

> On the New postcard screen I have to scroll to discover Place, and it is hard to see where photos end and writing begins. Put Place near the top, group the photo controls and message fields into their own sections, and keep the “How did you feel?” emoji grid that already works for me.

**Result.** Place sits directly under the title. Mood, Photos, and Your message each have a distinct area.

#### Require a named place

**Prompt**

> Every Memory Map postcard belongs somewhere, so require both a pin and a place name. Use my current location when available and try to fill in the name. Let me type a more specific place, such as the café where we ate, or pick a pin myself when location is unavailable. Check both values before saving or starting an invitation.

**Result.** The editor shows the required place at the top. I can use the detected coordinate and still write my own place name.

#### Make Invite respond to missing information

**Prompt**

> On New postcard, tapping Invite looks like it does nothing when I have a current location but the place name is empty. Move the cursor into the name field and tell me what to enter. If I still need a pin, open the map picker. Once the place is complete, let me reach Write together even before I’ve written my half.

**Result.** **Invite** takes me to the missing input. Once I complete it, I can open the invitation page.

#### Make the feedback noticeable

**Prompt**

> The small inline hint is easy to miss. When I tap Invite with a missing place name, show a short English toast above the keyboard and keep the name field focused. If the map picker opens, show a toast there explaining that I need to choose a spot. Clear the toast automatically and let it appear again if I tap Invite again.

**Result.** The prompt stays visible for about three seconds without blocking typing or choosing the pin.

### Round 6 — Making the Final demo work for a remote friend

#### Send a link someone can open on cellular data

**Prompt**

> Make the Final easy for my teacher to test from a fresh copy of the project. I want to run the app locally and send a postcard to a friend who might be on cellular data or in another city. Give the teacher a simple way to start sharing on their Mac and get a public HTTPS link from the simulator. Let someone in the room scan a QR code for the same card. Test a real submission through the public guest page and check the friend’s words on the postcard in the app.

**Result.** The teacher double-clicks **Start Sharing.command** and sends the link from **Invite**. Codex tested the public form with a fictional card, checked the QR code, and verified that the submitted words appeared on the back in the simulator. The Mac hosts the demo while the friend writes.

## Try the sample postcards

On a fresh install, tap **Map** to see four New York City pins. Tap the curious face at Doyers Street to see the street photo, then tap **Turn over** to read the note. Try the wistful face at Pebble Beach, the amused face at the Tompkins Square Dog Run, or the relaxed face on the High Line to read three other moments.

The four photos and fictional journal entries are bundled with the app. Opening the cards works without a photo import, a location fix, or the sharing service. An existing journal keeps its own collection. Samples can be edited or deleted, and deleted cards stay deleted when the app reopens.

The following photos were resized for the app. Each bundled copy is available under the license linked beside it. Open **… → View full photo** on a postcard to see the photographer credit and source.

- **Doyers Street Chinatown**, photographed by Beyond My Ken. [Original photograph](https://commons.wikimedia.org/wiki/File:Doyers_Street_Chinatown.jpg) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
- **View from Pebble Beach**, photographed by Kidfly182. [Original photograph](https://commons.wikimedia.org/wiki/File:View_from_Pebble_Beach.jpg) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- **Tompkins Big Dog Run**, photographed by David Shankbone. [Original photograph](https://commons.wikimedia.org/wiki/File:Tompkins_Big_Dog_Run.jpg) · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
- **High Line 20th Street looking downtown**, photographed by Beyond My Ken. [Original photograph](https://commons.wikimedia.org/wiki/File:High_Line_20th_Street_looking_downtown.jpg) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)

## Write together

Choose **Invite** in the editor or in a saved card’s **…** menu. A new card needs a map pin and a place name. You can invite someone before writing your own words. **Create invitation link** shares this card’s place, date, cover and your half. Send the link from the iOS share sheet. The first friend to submit a name, mood and note fills the other half in their browser. Both halves appear on the back of the same pin. Open the app to sync; pending edits retry when the server is reachable. Deleting a shared card also closes its link.

### Final demo with a remote friend

1. On the Mac, double-click **Sharing/Start Sharing.command** in Finder. Wait for **Ready** and leave the window open with the Mac awake. The launcher uses Python 3 and the SSH client included with macOS to connect the guest page to localhost.run.
2. Run Memory Map in the iPhone simulator. Choose a sample postcard or write one of your own. Tap **Invite** and **Create invitation link**. The simulator connects to the Mac automatically.
3. Tap **Share invitation** and send the HTTPS link to a friend, or let them scan the QR code. They can open the page on cellular data or another Wi-Fi network. They enter a name, pick a mood, write a note and tap **Add my half**.
4. Open the postcard and turn it over to see both halves. **Check for a reply** refreshes it immediately.

The public URL is temporary. If the launcher stops or the address rotates, reopen the invitation in the app and send the refreshed link. Starting sharing again on the same Mac keeps the saved contributions. Public-demo cards are stored in `~/Library/Application Support/Memory Map Sharing/online-cards.sqlite3`. The public connection forwards only the guest port. [localhost.run documentation](https://localhost.run/docs/)

For a physical **author** iPhone, run `./Sharing/"Start Sharing.command" --lan --address "$(scutil --get LocalHostName).local"` from the project directory. Connect the iPhone to the Mac’s Wi-Fi and enter the printed app endpoint under **Connection settings**. The invited friend can still be anywhere.

For a local-only rehearsal, run `python3 Sharing/server.py`, set **Connection settings** to `http://localhost:8769`, and use **Open guest page**. To switch back to the remote Final demo, use `http://localhost:8781`. The original local sharing database is `cards.sqlite3`. Use `--lan --address <Mac-name>.local` for LAN guest links, or `--public-url` with your own HTTPS address forwarded to the guest port (8770).
