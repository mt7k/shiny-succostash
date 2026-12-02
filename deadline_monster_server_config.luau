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

local CONFIG = {
    -- Game
    round_length_seconds = 100,

    -- Chat
    set_join_message = "The monster is hunting.",
    spawn_disabled_reason_intermission = "Be patient.",
    monster_singleplayer_unobscured_announcements = {
        "you will die",
        "dont hide from me",
        "i am hungry",
        "you are running out of time",
        "i will find you",
        "i see you",
        "you're already dead",
    },
    monster_multiplayer_unobscured_announcements = {
        "you will all die",
        "none of you can run from me",
        "you are all running out of time",
        "i see you all",
        "one by one",
        "picking you all apart",
        "ripping you all apart",
    },

    -- Prefixes
    chat_command_prefix = ":",
    shared_ambience_restore_prefix = "RESTORE",

    -- TimerSettings
    ambience_timer_ranges = {
        horror_ambience_blip = NumberRange.new(30, 120),
        physical_horror_ambience_no_loop = NumberRange.new(30, 60),
        physical_horror_blip_behind_player = NumberRange.new(60, 180),
        physical_horror_blip_hovering = NumberRange.new(120, 240),
        physical_horror_ambience_far_away = NumberRange.new(45, 90),
    },

    -- Map
    map_config = {gamemode = "NONE", is_day = false, lights_out = true, map = "test2_crossroad_night", time = 0},
    map_preset = "darkworld",
    kill_map_lights = true,

    -- Entities
    monster_count = 0,
    enemy_bot_count = 6,

    -- Server Variable Defaults
    monsterShieldsEnabled = false,
    spawnWithDefaultGuns = false,

    -- Weapon restructions
    restricted_attachment_codes = {
        "sno_vulkan_pg_7vl_heat_warhead",
        "sno_vulkan_og_7v_frag_warhead",
    },
}

return CONFIG