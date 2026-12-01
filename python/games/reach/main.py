from __future__ import annotations
import argparse
import sys
import time
from pathlib import Path
import cv2
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import kit
from angles import IDX
from body import BodyTracker
from camera import CameraStream
from draw import COLOR_ENDING, draw_body, draw_burst, draw_targets
from smooth import PointSmoother
from game import CALM, ENDING, FINISHED, PAUSED, RUNNING, TIMED, ReachGame
from screens import (LOOK, StartMenu, draw_hud, draw_pause_button,
                     draw_pause_menu, draw_summary, note, pause_zone,
                     pause_zones, picture, summary_zones)
from settings import Screen
from targets import LIFETIME
import audio as audio_mod
SUMMARY_FADE = 0.9
def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--camera", type=int, default=0)
    parser.add_argument("--mode", choices=(TIMED, CALM), default=TIMED)
    parser.add_argument("--duration", type=float, default=60.0)
    parser.add_argument("--lifetime", type=float, default=LIFETIME)
    parser.add_argument("--width", type=int, default=1280)
    parser.add_argument("--height", type=int, default=720)
    parser.add_argument("--body", action="store_true")
    parser.add_argument("--no-smoothing", action="store_true")
    parser.add_argument("--no-mirror", action="store_true")
    parser.add_argument("--sound", type=int, default=audio_mod.VOL_DEFAULT)
    parser.add_argument("--no-sound", action="store_true")
    args = parser.parse_args()
    stream = CameraStream(args.camera)
    if not stream.opened:
        return 1
    tracker = BodyTracker()
    smoother = None if args.no_smoothing else PointSmoother()
    if not tracker.available:
        stream.release()
        return 1
    game = ReachGame(mode=args.mode, duration=args.duration,
                     lifetime=args.lifetime)
    menu = StartMenu(args.width, args.height,
                     minutes=max(1, int(round(args.duration / 60.0))),
                     mode=args.mode)
    sound = None if args.no_sound else audio_mod.Audio(volume=args.sound)
    if sound is not None and sound.volume > 0:
        sound.start()
    view = {"w": args.width, "h": args.height}
    stop_screen = Screen({"stop": pause_zone(args.width, args.height)})
    pause_screen = Screen(pause_zones(args.width, args.height))
    over_screen = Screen(summary_zones(args.width, args.height))
    window = "reach"
    cv2.namedWindow(window, cv2.WINDOW_NORMAL)
    cv2.resizeWindow(window, args.width, args.height)
    start = time.perf_counter()
    last_seq = -1
    ended = False
    finished_at = 0.0
    burst = None
    quitting = {"now": False}
    def relayout(w: int, h: int) -> None:
        view["w"], view["h"] = w, h
        menu.resize(w, h)
        stop_screen.zones = {"stop": pause_zone(w, h)}
        pause_screen.zones = pause_zones(w, h)
    def start_session() -> None:
        nonlocal start, ended, burst
        game.mode = menu.mode
        game.duration = menu.minutes * 60.0
        game.reset()
        start = time.perf_counter()
        ended = False
        burst = None
        menu.open = False
    def to_menu() -> None:
        menu.open = True
    def on_mouse(event, x, y, flags, param):
        if menu.open:
            hit = menu.on_mouse(event, x, y, flags, param)
            if hit == "begin":
                start_session()
            return
        phase = game.state.phase
        if phase == FINISHED:
            hit = over_screen.on_mouse(event, x, y, flags, param)
            if hit == "again":
                start_session()
            elif hit == "menu":
                to_menu()
            elif hit == "close":
                quitting["now"] = True
            return
        if phase == PAUSED:
            hit = pause_screen.on_mouse(event, x, y, flags, param)
            if hit == "resume":
                game.resume(time.perf_counter() - start)
            elif hit == "finish":
                game.begin_ending(time.perf_counter() - start)
            return
        if phase == RUNNING:
            hit = stop_screen.on_mouse(event, x, y, flags, param)
            if hit == "stop":
                game.pause(time.perf_counter() - start)
    cv2.setMouseCallback(window, on_mouse)
    while not quitting["now"]:
        raw, seq = stream.read()
        if raw is None:
            if not stream.opened:
                break
            time.sleep(0.002)
            continue
        if seq == last_seq:
            time.sleep(0.001)
            continue
        last_seq = seq
        try:
            _, _, ww, wh = cv2.getWindowImageRect(window)
        except cv2.error:
            ww, wh = view["w"], view["h"]
        if ww < 200 or wh < 200:
            ww, wh = view["w"], view["h"]
        if ww != view["w"] or wh != view["h"]:
            relayout(ww, wh)
        w, h = view["w"], view["h"]
        pic = picture(raw.shape[1], raw.shape[0], w, h)
        frame = cv2.resize(raw, (pic.w, pic.h), interpolation=cv2.INTER_LINEAR)
        if not args.no_mirror:
            frame = cv2.flip(frame, 1)
        canvas = np.empty((h, w, 3), np.uint8)
        kit.gradient(canvas, LOOK.top, LOOK.bottom)
        now = time.perf_counter() - start
        tracker.update(frame, now)
        if menu.open:
            canvas[pic.y:pic.y1, pic.x:pic.x1] = frame
            menu.draw(canvas, seen=tracker.torso is not None)
            cv2.imshow(window, canvas)
            cv2.waitKey(1)
            if cv2.getWindowProperty(window, cv2.WND_PROP_VISIBLE) < 1:
                break
            continue
        drawn = tracker.points
        if smoother is not None and drawn is not None:
            drawn = smoother(drawn, tracker.visibility, now)
        before = game.target
        scored = game.update(drawn, tracker.visibility, IDX, tracker.torso,
                             now, pic.w, pic.h)
        if scored and before is not None:
            burst = (before.x, before.y, before.radius, scored[-1].band, now)
        if sound is not None:
            for hit in scored:
                if hit.bonus:
                    sound.reward()
                else:
                    sound.hit()
        if args.body:
            unit = (tracker.torso / 22.0) if tracker.torso else 4.0
            draw_body(frame, drawn, tracker.visibility, tracker.discarded,
                      unit)
        phase = game.state.phase
        if phase == ENDING:
            fade = 1.0 - game.ending_progress(now)
            draw_targets(frame, game.targets, now, fade=fade,
                         colour_override=COLOR_ENDING)
        elif phase == RUNNING:
            draw_targets(frame, game.targets, now)
            draw_burst(frame, burst, now)
        canvas[pic.y:pic.y1, pic.x:pic.x1] = frame
        draw_hud(canvas, game, now)
        if phase == FINISHED:
            if not ended:
                if sound is not None:
                    sound.done()
                finished_at = now
                ended = True
            fade = min(1.0, (now - finished_at) / SUMMARY_FADE)
            over_screen.zones = draw_summary(canvas, game.summary(now),
                                             game.mode, fade)
        elif phase == PAUSED:
            draw_pause_menu(canvas)
        elif phase == RUNNING:
            draw_pause_button(canvas)
            if tracker.torso is None:
                note(canvas, "step back so the camera can see all of you")
        cv2.imshow(window, canvas)
        cv2.waitKey(1)
        if cv2.getWindowProperty(window, cv2.WND_PROP_VISIBLE) < 1:
            break
    if sound is not None:
        sound.stop()
    tracker.close()
    stream.release()
    cv2.destroyAllWindows()
    return 0
if __name__ == "__main__":
    sys.exit(main())
