// A 3D board too slow for its display: first fewer MSAA samples, then the display asked
// for 60 Hz while it draws. On a 90 Hz display 60 frames a second show two refreshes and
// one in turn; at 60 Hz each shows for one, so a steady 60 looks smoother than 90 with
// refreshes missed.
//
// `step` is called each pass of the loop, `drawing` true when the pass drew the 3D board,
// ready and shown. The gaps between passes that drew it are timed, each at most LONGEST
// refreshes, so one hitch can't make a window slow. After WINDOW of them, the refreshes
// missed are the display's refreshes in that time less the frames drawn; if more than one
// frame in MISSED_PER misses one, the board is slow. Found slow the first time,
// `step` returns true, once (the app then draws fewer samples), and times again. Found
// slow a second time on a display faster than 60, `wants_60` holds while it draws. A 60 Hz
// display, or one whose rate is unknown (`hz` 0), is never asked for less.
namespace frame_pace;
import std;

let WINDOW = 60;
let MISSED_PER = 20;
let LONGEST = 3.0;
// A gap over HITCH seconds is a hitch (a season's photograph loading), not the board's pace.
let HITCH = 0.1;

// Timing at the full samples; at fewer, timing for 60 Hz; 60 Hz asked; at fewer on a
// 60 Hz display, timed no more.
let TIMING = 0;
let TIMING_FEWER = 1;
let AT_60 = 2;
let DONE = 3;

struct Pace {
    state: i32 = TIMING,
    gaps:  i32 = 0,     // gaps timed in this window
    sum:   f64 = 0.0,   // their seconds
    last:  f64 = -1.0,  // when the last pass drew the board, -1 if the last pass didn't
}

// The display's refreshes missed over `gaps` frames that took `seconds`, at `hz`.
fn missed(seconds: f64, gaps: i32, hz: f32) -> f64 { seconds * hz - gaps }

// One pass of the loop at `now` (seconds) on a display of `hz`; true, once, when the board
// should draw fewer samples.
fn step(p: Pace&, drawing: bool, now: f64, hz: f32) -> bool {
    var fewer = false;
    if p.state < AT_60 && drawing && p.last >= 0.0 && now - p.last < HITCH {
        p.sum += if hz > 0.0 { min(now - p.last, LONGEST / hz) } else { now - p.last };
        p.gaps++;
        if p.gaps == WINDOW {
            if hz > 0.0 && missed(p.sum, p.gaps, hz) * MISSED_PER > WINDOW {
                fewer = p.state == TIMING;
                p.state = if p.state == TIMING_FEWER { AT_60 } else if hz > 61.0 { TIMING_FEWER } else { DONE };
            }
            p.gaps = 0;
            p.sum = 0.0;
        }
    }
    p.last = if drawing { now } else { -1.0 };
    return fewer;
}

// Whether the display should be asked for 60 Hz on this pass.
fn wants_60(p: Pace, drawing: bool) -> bool { p.state == AT_60 && drawing }
