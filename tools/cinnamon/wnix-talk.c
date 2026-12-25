// Hold Right Alt for Voxtype. A tap still reaches the application as Compose.
#include <X11/XKBlib.h>
#include <X11/keysym.h>
#include <X11/extensions/XTest.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static Display *display;
static Window root;
static KeyCode right_alt;
static const int hold_ms = 300;

// Look up the physical key. Its symbol may be Alt_R, Multi_key or AltGr.
static KeyCode find_right_alt(void)
{
    XkbDescPtr map = XkbGetKeyboard(display, XkbAllComponentsMask, XkbUseCoreKbd);
    KeyCode code = 0;
    if (!map)
        return 0;
    for (int i = map->min_key_code; i <= map->max_key_code; ++i)
        if (!memcmp(map->names->keys[i].name, "RALT", XkbKeyNameLength))
            code = i;
    XkbFreeKeyboard(map, XkbAllComponentsMask, True);
    return code;
}

static void bind_key(unsigned int mods)
{
    XGrabKey(display, right_alt, mods, root, False, GrabModeAsync, GrabModeSync);
}

static void tap(unsigned int mods)
{
    XUngrabKey(display, right_alt, mods, root);
    XTestFakeKeyEvent(display, right_alt, True, 0);
    XTestFakeKeyEvent(display, right_alt, False, 0);
    bind_key(mods);
    XFlush(display);
}

static void handle_press(unsigned int mods)
{
    // Let the next key through for Alt shortcuts and AltGr characters.
    XAllowEvents(display, SyncKeyboard, CurrentTime);
    XFlush(display);
    struct pollfd socket = { .fd = ConnectionNumber(display), .events = POLLIN };
    int recording = 0;
    for (;;) {
        if (!recording && !XPending(display)) {
            // X11 may wake poll for a reply that carries no keyboard event.
            int ready = poll(&socket, 1, hold_ms);
            if (ready != 0)
                continue;
            XAllowEvents(display, AsyncKeyboard, CurrentTime);
            XFlush(display);
            if (system("voxtype record start") != 0)
                return;
            recording = 1;
        }
        XEvent event;
        XNextEvent(display, &event);
        if (event.type == KeyRelease && event.xkey.keycode == right_alt) {
            if (!recording)
                tap(mods);
            else if (system("voxtype record stop") != 0)
                fputs("Could not stop dictation\n", stderr);
            return;
        }
        if (!recording && (event.type == KeyPress || event.type == KeyRelease)) {
            XAllowEvents(display, ReplayKeyboard, CurrentTime);
            return;
        }
    }
}

int main(void)
{
    display = XOpenDisplay(NULL);
    if (!display || !(right_alt = find_right_alt())) {
        fputs("Cannot find Right Alt on the X11 display\n", stderr);
        return 1;
    }
    root = DefaultRootWindow(display);
    XkbSetDetectableAutoRepeat(display, True, NULL);
    unsigned int num = XkbKeysymToModifiers(display, XK_Num_Lock);
    bind_key(0);
    bind_key(LockMask);
    bind_key(num);
    bind_key(num | LockMask);

    for (;;) {
        XEvent event;
        XNextEvent(display, &event);
        if (event.type == KeyPress && event.xkey.keycode == right_alt)
            handle_press(event.xkey.state & (num | LockMask));
    }
}
