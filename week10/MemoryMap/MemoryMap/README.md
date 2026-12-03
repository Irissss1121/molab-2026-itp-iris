# Week 11 – Memory Map

Memory Map lets me save a mood or a short note at my current location and read it later by tapping the pin.

## Map postcards

On Home, I swipe through the five newest postcards, starting with the latest. I tap the front card to open it or **View all** to browse and search every postcard by month. **How are you feeling?** opens the editor so I can record a mood. I use the floating Home, Map and + controls. The magnifying glass on the map searches older postcards. I tap **+** to make a postcard at my current location, or choose a place on the map. I can tap a mood face, use my own wording, take a photo on an iPhone, or pick pictures from my library. On the map I can see how I felt at each place before opening a card. A pin can show two faces when I recorded different moods at the same spot. Private cards are saved on the device. I can explicitly share a single card with a friend. Tapping a pin shows the photo side of a postcard. I tap the card to turn it over and read my words and mood beside a postmark showing where and when I wrote them. **Edit message** opens the postcard for editing. Cards without a photo show a map of the spot on the front. The visit arrows let me browse other postcards from the same place.

To try it in Xcode, open `MemoryMap.xcodeproj`, choose an iPhone simulator, and press Run. Drag a sample photo from Finder onto the simulator to add it to Photos. Use **Photo library** in the editor and pick a location manually if a simulated location isn’t set. To try the camera shutter, run the app on an iPhone.

## Try the sample postcards

On a fresh install, tap **Map** to see four New York City pins. Tap the curious face at Doyers Street to see the street photo, then tap **Turn over** to read the note. Try the wistful face at Pebble Beach, the amused face at the Tompkins Square Dog Run, or the relaxed face on the High Line to read three other moments.

The four photos and fictional journal entries are bundled with the app. Opening the cards works without a photo import, a location fix, or the sharing service. An existing journal keeps its own collection. Samples can be edited or deleted, and deleted cards stay deleted when the app reopens.

The following photos were resized for the app. Each bundled copy is available under the license linked beside it. Open **… → View full photo** on a postcard to see the photographer credit and source.

- **Doyers Street Chinatown**, photographed by Beyond My Ken. [Original photograph](https://commons.wikimedia.org/wiki/File:Doyers_Street_Chinatown.jpg) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
- **View from Pebble Beach**, photographed by Kidfly182. [Original photograph](https://commons.wikimedia.org/wiki/File:View_from_Pebble_Beach.jpg) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- **Tompkins Big Dog Run**, photographed by David Shankbone. [Original photograph](https://commons.wikimedia.org/wiki/File:Tompkins_Big_Dog_Run.jpg) · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
- **High Line 20th Street looking downtown**, photographed by Beyond My Ken. [Original photograph](https://commons.wikimedia.org/wiki/File:High_Line_20th_Street_looking_downtown.jpg) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)

## Write together

Choose **Invite a friend** in the editor or in a saved card’s **…** menu. A new card needs a location, but you can invite someone before writing your own words. **Create invitation link** shares this card’s place, date, cover and your half. Send the link from the iOS share sheet. The first friend to submit a name, mood and note fills the other half in their browser. Both halves appear on the back of the same pin. Open the app to sync; pending edits retry when the server is reachable. Deleting a shared card also closes its link.

From the directory containing `MemoryMap.xcodeproj`, start the Mac sharing service with Python 3:

```sh
python3 Sharing/server.py --lan --address "$(scutil --get LocalHostName).local"
```

Keep the Mac awake and the service running. The simulator uses `http://localhost:8769`. On an iPhone, open **Sharing server** in the invitation screen and enter the printed app endpoint; allow local network access. Friends can open the link on the same Wi-Fi when the network allows devices to reach one another. Running without `--lan` gives a Mac/simulator-only preview. The server stores shared cards in `~/Library/Application Support/Memory Map Sharing/cards.sqlite3`.

The browser and the owner's API use separate ports. For an internet guest link, forward an HTTPS address **only to the guest port (8770)** and pass that origin to `--public-url` when starting the service. The owner's API stays on the local network. Anyone with the invitation can view that one card, so send it directly to the friend you want to write with.

## AI Use

I used ChatGPT to plan the first prototype and Codex to generate and revise the SwiftUI code. Codex implemented the MapKit map, location permissions, and local storage with SwiftData. When the Add Memory button stayed disabled, Codex checked the running iPhone simulator and found that it needed a simulated location.

After trying the first version, I wanted to do more than drop a pin. Codex added a form for writing and editing memories, tested that saved notes could be reopened after restarting the app, and added English comments to help me follow the code.

Codex also helped me turn the journal into a map of postcards, add the camera and photo picker, connect multiple visits at one spot, and design and implement the two-sided postcard reader. I shared visual references with Codex to refine the photo stack and glass navigation bar. I compared interactive color and layout previews with Codex and chose a photo-first card with a mood sticker at its edge. Codex used the same stickers on the map and in the mood picker, which also lets me write my own mood.

Codex helped implement and test the invite-first and write-first workflows, the browser reply form, and the three-control navigation.

### Prompt

> Help me build Memory Map in my existing SwiftUI project at `week10/MemoryMap`. Use MapKit to show the map and Core Location to request my location while the app is open. When I tap **Add Memory**, capture where I am at that moment and let me choose a mood, write a short note, or both. When I tap **Save**, store the coordinates, date, mood, and note on my device and place a pin there. I want to tap that pin later to read or edit the memory.
>
> Keep the Swift code simple enough for me to explain in class. Add short English `//` comments where the app gets my location and saves a memory. Test it in the iPhone simulator and show me how to set a simulated location, save a memory, and check that it is still there after I close and reopen the app.
