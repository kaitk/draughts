// The slow 3D board's fallback (frame_pace): it counts the display's refreshes the board
// missed, not how far its average gap is over a refresh. On a 90 Hz display, frames 13.6
// ms apart (portrait's 2× MSAA on the Galaxy Tab A11+) average 1.22 refreshes, under the
// old 1.25, yet miss about one refresh in five: found slow, they ask for 60 Hz, and so do
// frames missing one in 14. A board keeping up stays at the full samples and the display's
// rate; one missing one refresh in 20 stays too, and so does one with a single long frame
// in each 60; a 60 Hz display is never asked for less; a hitch is left out.
import std;
import vec;
import model3d from "../../src/model3d";

let STATES = ["timing", "timing at fewer", "60 Hz asked", "at fewer, timed no more"];

// Runs `frames` drawn passes, `gap` seconds apart, with every `every`th `late` seconds
// longer, from `now`; prints when the board was told to draw fewer samples and where the
// pace ended. Returns the time after the last pass.
fn run(name: const u8[:], p: frame_pace::Pace&, now: f64, frames: i64, gap: f64, hz: f32,
       every: i64 = 0, late: f64 = 0.0) -> f64 {
    var t = now;
    var line: u8[>..] = [];
    for i in frames {
        if frame_pace::step(p, true, t, hz) { format(line, " fewer at frame ", i, ";"); }
        t += gap;
        if every > 0 && i % every == every - 1 { t += late; }
    }
    print(name, ":", line, " ", STATES[p.state], ", 60 Hz wanted while drawing: ",
          frame_pace::wants_60(p, true), ", while not: ", frame_pace::wants_60(p, false));
    return t;
}

fn main() {
    let hz90: f32 = 90.0;
    // 9.5 ms a frame keeps up at 90 Hz.
    var p = frame_pace::Pace { .. };
    run("9.5 ms at 90 Hz", p, 0.0, 600, 0.0095, hz90);

    // 11.1 ms, a refresh a frame, with one in 20 a refresh late: 5% missed.
    p = frame_pace::Pace { .. };
    run("one in 20 late at 90 Hz", p, 0.0, 600, 1.0 / 90.0, hz90, 20, 1.0 / 90.0);

    // 17 ms at 4×, then 13.6 ms at 2×: fewer samples, then 60 Hz.
    p = frame_pace::Pace { .. };
    var t = run("17 ms at 90 Hz", p, 0.0, 61, 0.017, hz90);
    run("then 13.6 ms", p, t, 120, 0.0136, hz90);

    // 17 ms at 4×, then 10 ms at 2×: fewer samples, and the display's rate kept.
    p = frame_pace::Pace { .. };
    t = run("17 ms at 90 Hz", p, 0.0, 61, 0.017, hz90);
    run("then 10 ms", p, t, 600, 0.010, hz90);

    // 20 ms on a 60 Hz display: fewer samples, never 60 Hz asked.
    p = frame_pace::Pace { .. };
    t = run("20 ms at 60 Hz", p, 0.0, 61, 0.020, 60.0);
    run("then 20 ms", p, t, 600, 0.020, 60.0);

    // One in 14 a refresh late, 7%, as the turned wood's 2× in portrait once the pieces'
    // finest figure was left out: slow, so 60 Hz.
    p = frame_pace::Pace { .. };
    t = run("17 ms at 90 Hz", p, 0.0, 61, 0.017, hz90);
    run("then one in 14 late", p, t, 120, 1.0 / 90.0, hz90, 14, 1.0 / 90.0);

    // A hitch of 80 ms once in each window counts as two refreshes missed, not seven.
    p = frame_pace::Pace { .. };
    run("one 80 ms hitch a window", p, 0.0, 600, 1.0 / 90.0, hz90, 60, 0.069);

    // A hitch of a quarter second every 30 frames isn't the board's pace.
    p = frame_pace::Pace { .. };
    run("10 ms with hitches", p, 0.0, 600, 0.010, hz90, 30, 0.25);

    // Passes that don't draw the board break the timing: 17 ms gaps between single drawn
    // passes are never timed.
    p = frame_pace::Pace { .. };
    var tt = 0.0;
    for i in 600 {
        frame_pace::step(p, i % 2 == 0, tt, hz90);
        tt += 0.017;
    }
    print("drawn every other pass: ", STATES[p.state]);

    // A display of unknown rate is never found slow.
    p = frame_pace::Pace { .. };
    run("17 ms, rate unknown", p, 0.0, 600, 0.017, 0.0);
}
