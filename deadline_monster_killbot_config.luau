-- Type Aliases
type luauInstance = {}
type clientEventArguments = {
    action: string,
}
type serverEventArguments = {
    action: string,
}
type Timer = {
    new: thread,
    expire: thread,
    expired: (boolean),
    timeout: number,
    next_time: number
}
type TimerSettings = {
    timer: Timer,
    time_range: NumberRange,
    primed: boolean
}

local KILLBOT_CONFIG = {
    -- Bot
    next_linger_range = NumberRange.new(2, 10),
    next_chase_update_delay = NumberRange.new(0.25, 0.25),
    chase_no_sight_timeout_range = NumberRange.new(7, 15),
}

return KILLBOT_CONFIG