-- Small framework helpers (ax.p/size/rect/colors, handler and alignment enums).
local ax = ax
if ax == nil then

    return
end

if not ax.p then
    local nvec2 = vec2_new
    if nvec2 then
        function ax.vec2(_x, _y)
            if nil == _y then
                return nvec2(_x.x, _x.y)
            else
                return nvec2(_x, _y)
            end
        end
        function ax.p(_x, ...)
            return ax.vec2(_x, ...)
        end
    end
end

if not ax.size then
    function ax.size(_width, _height)
        return ax.p(_width, _height)
    end
end

if not ax.rect then
    function ax.rect(_x, _y, _width, _height)
        return { x = _x, y = _y, width = _width, height = _height }
    end
end

if not ax.c3b then
    function ax.c3b(_r, _g, _b)
        return { r = _r, g = _g, b = _b }
    end
end
if not ax.c4b then
    function ax.c4b(_r, _g, _b, _a)
        return { r = _r, g = _g, b = _b, a = _a }
    end
end
if not ax.c4f then
    function ax.c4f(_r, _g, _b, _a)
        return { r = _r, g = _g, b = _b, a = _a }
    end
end

ax.Handler = ax.Handler or {}
local handlerDefaults = {
    NODE = 0, MENU_CLICKED = 1, CALLFUNC = 2, SCHEDULE = 3, TOUCHES = 4,
    KEYPAD = 5, ACCELEROMETER = 6,
    CONTROL_TOUCH_DOWN = 7, CONTROL_TOUCH_DRAG_INSIDE = 8,
    CONTROL_TOUCH_DRAG_OUTSIDE = 9, CONTROL_TOUCH_DRAG_ENTER = 10,
    CONTROL_TOUCH_DRAG_EXIT = 11, CONTROL_TOUCH_UP_INSIDE = 12,
    CONTROL_TOUCH_UP_OUTSIDE = 13, CONTROL_TOUCH_UP_CANCEL = 14,
    CONTROL_VALUE_CHANGED = 15,
    WEBSOCKET_OPEN = 16, WEBSOCKET_MESSAGE = 17, WEBSOCKET_CLOSE = 18,
    WEBSOCKET_ERROR = 19, GL_NODE_DRAW = 20,
    SCROLLVIEW_SCROLL = 21, SCROLLVIEW_ZOOM = 22,
    TABLECELL_TOUCHED = 23, TABLECELL_HIGHLIGHT = 24,
    TABLECELL_UNHIGHLIGHT = 25, TABLECELL_WILL_RECYCLE = 26,
    TABLECELL_SIZE_FOR_INDEX = 27, TABLECELL_AT_INDEX = 28,
    TABLEVIEW_NUMS_OF_CELLS = 29,
    HTTPREQUEST_STATE_CHANGE = 30,
    ASSETSMANAGER_PROGRESS = 31, ASSETSMANAGER_SUCCESS = 32,
    ASSETSMANAGER_ERROR = 33, STUDIO_EVENT_LISTENER = 34,
    ARMATURE_EVENT = 35, EVENT_ACC = 36, EVENT_CUSTIOM = 37,
    EVENT_KEYBOARD_PRESSED = 38, EVENT_KEYBOARD_RELEASED = 39,
    EVENT_TOUCH_BEGAN = 40, EVENT_TOUCH_MOVED = 41, EVENT_TOUCH_ENDED = 42,
    EVENT_TOUCH_CANCELLED = 43, EVENT_TOUCHES_BEGAN = 44,
    EVENT_TOUCHES_MOVED = 45, EVENT_TOUCHES_ENDED = 46,
    EVENT_TOUCHES_CANCELLED = 47,
    EVENT_MOUSE_DOWN = 48, EVENT_MOUSE_UP = 49, EVENT_MOUSE_MOVE = 50,
    EVENT_MOUSE_SCROLL = 51, EVENT_SPINE = 52,
    EVENT_PHYSICS_CONTACT_BEGIN = 53, EVENT_PHYSICS_CONTACT_PRESOLVE = 54,
    EVENT_PHYSICS_CONTACT_POSTSOLVE = 55, EVENT_PHYSICS_CONTACT_SEPARATE = 56,
    EVENT_FOCUS = 57,
    EVENT_CONTROLLER_CONNECTED = 58, EVENT_CONTROLLER_DISCONNECTED = 59,
    EVENT_CONTROLLER_KEYDOWN = 60, EVENT_CONTROLLER_KEYUP = 61,
    EVENT_CONTROLLER_KEYREPEAT = 62, EVENT_CONTROLLER_AXIS = 63,
    EVENT_SPINE_ANIMATION_START = 64, EVENT_SPINE_ANIMATION_END = 65,
    EVENT_SPINE_ANIMATION_COMPLETE = 66, EVENT_SPINE_ANIMATION_EVENT = 67,
}
for k, v in pairs(handlerDefaults) do
    if ax.Handler[k] == nil then ax.Handler[k] = v end
end

if ax.PROGRESS_TIMER_TYPE_RADIAL == nil then
    ax.PROGRESS_TIMER_TYPE_RADIAL = 0x0
end
if ax.PROGRESS_TIMER_TYPE_BAR == nil then
    ax.PROGRESS_TIMER_TYPE_BAR = 0x1
end

if not ax.TextHAlignment then
    ax.TextHAlignment = { LEFT = 0, CENTER = 1, RIGHT = 2 }
end
if not ax.TextVAlignment then
    ax.TextVAlignment = { TOP = 0, CENTER = 1, BOTTOM = 2 }
end
