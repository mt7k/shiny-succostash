-- # Server Autorun
local branch = "main"
if shared.isLoadingPreMainBranch == true then
    branch = "pre-main"
end

local domain = "https://raw.githubusercontent.com/mt7k/shiny-succostash/refs/heads/".. branch.. "/"
set_require_domain(domain)

-- # Killer Bot Handling
local killbot_module = {}

-- Modules
local KILLBOT_CONFIG = require("deadline_monster_killbot_config.luau")
local UTILITY_MODULE = require("deadline_monster_global_utility.luau")
local SERVER_SOUNDS = require("deadline_monster_sounds.luau")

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
type killbot_properties = {
    runtime_loop: {
        currently_looping: boolean,
    },
    combat: {
        attacking: boolean,
    },
    detection: {
        detected_player: boolean,
        player_detected: string | nil,
    },
    movement: {
        moving: boolean,
        lingering: boolean,
        chasing: boolean,
        next_linger_delay: TimerSettings,
        next_chase_update_delay: TimerSettings,
        next_position: Vector3 | nil
    },
    combat_properties: {
        weapon: string, -- "knife", "monster-instantkill" (maybe)
        weapon_range: number,
        damage_per_hit: number,
        next_hit_timer: TimerSettings,
    },
    detection_properties: {
        sight_distance: number,
        detection_angle_from_eyes: number,
        chase_no_sight_timeout_delay: TimerSettings,
    },
    movement_properties: {
        default_movement_speed: number,
        linger_movement_speed: number,
        chasing_movement_speed: number,
    },
}
type killbot_runtimes = {
    [string]: {
        currently_looping: boolean,
        can_loop: boolean,
    }
}


-- Variables
local current_killbots: {[string]: killbot_properties} = {}
local killbot_loop_status: killbot_runtimes = {}

-- \\ Bot Functions
local function getKillBotTable(bot: luauInstance)
    local bot_name = bot.name
    return current_killbots[bot_name]
end

local function setCombatProperties(weapon: string)
    local return_table = {
        weapon = weapon
    }

    if weapon == "knife" then
        return_table.weapon_range = 3
        return_table.damage_per_hit = 75
        return_table.next_hit_timer = UTILITY_MODULE:createTimerSettings(NumberRange.new(0.75, 2))
    end

    return return_table
end

local function setupKillBotTable(bot: luauInstance)
    local bot_name = bot.name
    if getKillBotTable(bot) == nil or getKillBotTable(bot) == {} then
        local new_killbot_tbl: killbot_properties = {
            runtime_loop = {
                currently_looping = false,
            },
            combat = {
                attacking = false,
            },
            detection = {
                detected_player = false,
                player_detected = nil,
            },
            movement = {
                moving = false,
                lingering = false,
                chasing = false,
                next_linger_delay = UTILITY_MODULE:createTimerSettings(KILLBOT_CONFIG.next_linger_range),
                next_chase_update_delay = UTILITY_MODULE:createTimerSettings(KILLBOT_CONFIG.next_chase_update_delay),
                next_position = nil
            },
            combat_properties = setCombatProperties("knife"),
            detection_properties = {
                sight_distance = 70,
                detection_angle_from_eyes = 105,
                chase_no_sight_timeout_delay = UTILITY_MODULE:createTimerSettings(KILLBOT_CONFIG.chase_no_sight_timeout_range),
            },
            movement_properties = {
                default_movement_speed = 1,
                linger_movement_speed = 0.75,
                chasing_movement_speed = 1.10,
            },
        }
        local new_loop_status = {
            currently_looping = false,
            can_loop = false,
        }

        current_killbots[bot_name] = new_killbot_tbl
        killbot_loop_status[bot_name] = new_loop_status
    else
        warn("bot", bot, "already has a table; remove it before setting up")
    end

    return current_killbots[bot_name], killbot_loop_status[bot_name]
end

local function isTargetValid(bot: luauInstance, target: luauInstance)
    local isValid = false
    -- is target alive (dummy check)
    if target.get_health() and target.get_health() > 0 then
        -- does the bot and the target oppose each other
        if bot.get_team() ~= target.get_team() then
            isValid = true
        end
    else
        warn("you are checking for a dead target,", target)
    end

    return isValid
end

local function botCheckForNearbyPlayer(bot: luauInstance)
    local killbot_table = getKillBotTable(bot)
    local sightDistance = killbot_table.detection_properties.sight_distance

    local foundPlayer = nil
    local closestDistanceOfFoundPlayer = nil
    for _, potentialPlayer in players.get_alive() do
        if isTargetValid(bot, potentialPlayer) then
            local botPosition: Vector3 = bot.get_position()
            local playerPosition: Vector3 = potentialPlayer.get_position()
            if playerPosition then
                local distance: number = (botPosition - playerPosition).Magnitude
                
                if distance < sightDistance then
                    if closestDistanceOfFoundPlayer == nil or closestDistanceOfFoundPlayer < distance then
                        foundPlayer = potentialPlayer
                        closestDistanceOfFoundPlayer = distance
                    end
                end
            end
        end
    end

    return foundPlayer
end

-- thanks to p0stm0rtal for the foundations of this code
local function botCheckToDealDamage(bot: luauInstance, target: luauInstance)
    --configureation
    local killbot_table = getKillBotTable(bot)
    
    local next_hit_timer = killbot_table.combat_properties.next_hit_timer
    if next_hit_timer.timer:expired() then
        local new_hit_cooldown = math.random(next_hit_timer.time_range.Min, next_hit_timer.time_range.Max)
        killbot_table.movement.next_linger_delay.timer.timeout = new_hit_cooldown
        killbot_table.movement.next_linger_delay.timer:reset()

        local botPosition = bot.get_position()
        local targetPosition = target.get_position()
        local bot_to_player_distance = (targetPosition - botPosition).Magnitude
        if bot_to_player_distance <= killbot_table.combat_properties.weapon_range then            
            local health = target.get_health()
            
            if health then
                target.deal_damage(killbot_table.combat_properties.damage_per_hit)
            else
                print("no health?", target.name)
            end
        end
    end
end

local function botIdle(bot: luauInstance)
    local killbot_table = getKillBotTable(bot)
    if killbot_table then
        local linger_timer = killbot_table.movement.next_linger_delay
        local movement_properties = killbot_table.movement_properties
        if linger_timer then
            if linger_timer.timer:expired() then
                if not killbot_table.movement.lingering == true then
                    bot.bot.set_behavior("BaseBehavior")
                    killbot_table.movement.lingering = true
                    killbot_table.movement.chasing = false
                end

                local new_linger_timeout = math.random(linger_timer.time_range.Min, linger_timer.time_range.Max)
                killbot_table.movement.next_linger_delay.timer.timeout = new_linger_timeout
                killbot_table.movement.next_linger_delay.timer:reset()

                local random_position_offset = Vector3.new(math.random(), 0, math.random())
                killbot_table.movement.next_position = bot.get_position() + random_position_offset
                bot.bot.set_move_destination(killbot_table.movement.next_position)
                bot.set_speed(movement_properties.default_movement_speed)
            end
        else
            warn("botIdle(", bot, "): killbot_table.movement.next_linger_delay not found.")
        end
    else
        warn("botIdle(", bot, "): killbot_table = nil")
    end
end

local function botChasing(bot: luauInstance, target: luauInstance)
    local killbot_table = getKillBotTable(bot)

    if killbot_table then
        local chase_update_timer = killbot_table.movement.next_chase_update_delay
        local movement_properties = killbot_table.movement_properties
        if chase_update_timer ~= nil then
            if chase_update_timer.timer:expired() then
                killbot_table.movement.next_chase_update_delay.timer:reset()
                local target_position = target.get_position()
                if target_position then
                    if killbot_table.movement.chasing ~= true then
                        bot.bot.set_behavior("PathfindToNearestPlayerBehavior")
                        killbot_table.movement.chasing = true
                        killbot_table.movement.lingering = false
                    end
                
                    killbot_table.movement.next_position = target_position
                    -- bot.bot.set_move_destination(killbot_table.movement.next_position)
                    bot.set_speed(movement_properties.chasing_movement_speed)
                else
                    bot.set_speed(movement_properties.default_movement_speed)
                end
            end
        else
            warn("botChasing(", bot, "): killbot_table.movement.next_linger_delay not found")
        end
    else
        warn("botChasing(", bot, "): killbot_table = nil")
    end
end

local function killbotLoop(bot: luauInstance)
    local bot_name = bot.name
    local loop_status = killbot_loop_status[bot_name]
    loop_status.currently_looping = true

    repeat
        if bot.is_alive() then
            local foundPlayer = botCheckForNearbyPlayer(bot)
            if foundPlayer then
                -- figure out what to do here
                botChasing(bot, foundPlayer)
                botCheckToDealDamage(bot, foundPlayer)
            else
                -- perform fail case for kill bot
                botIdle(bot)
            end
        else
            loop_status.can_loop = false
        end

        task.wait(1/3)
    until loop_status.can_loop == false

    loop_status.currently_looping = false
end

local function startKillbotLoop(bot: luauInstance)
    local bot_name = bot.name
    local killbot_table = getKillBotTable(bot)
    local loop_status = killbot_loop_status[bot_name]

    if killbot_table then
        if loop_status then
            print("startKillbotLoop(", bot, "): changing loop status")
            loop_status.can_loop = true
            task.spawn(killbotLoop, bot)
        else
            warn("startKillbotLoop: killbot_loop_status[bot_name] for", bot, "returned nil")
        end
    else
        warn("startKillbotLoop: getKillBotTable for", bot, "returned nil")
    end
end

local function attemptToEndKillbotLoop(bot: luauInstance)
    local bot_name = bot.name
    local killbot_table = getKillBotTable(bot)
    local loop_status = killbot_loop_status[bot_name]
    if killbot_table then
        if loop_status then
            loop_status.can_loop = false
        else
            warn("attemptToEndKillbotLoop: killbot_loop_status[bot_name] for", bot, "returned nil")
        end
    else
        warn("attemptToEndKillbotLoop: getKillBotTable for", bot, "returned nil")
    end
end


local function setupKillBotOnSpawn(bot: luauInstance)
    local bot_name = bot.name
    local killbot_table = current_killbots[bot_name] or setupKillBotTable(bot)
    bot.bot.set_behavior("BaseBehavior")

    -- give bot weapon
    print("setupKillBotOnSpawn(", bot, "): giving bot weapon")
    if killbot_table.combat_properties then
        if killbot_table.combat_properties.weapon == "knife" then
            local slot_code = "primary"
            local weapon_code = "M11_EOD"
            local setup_data = "[]" -- empty JSON array means no setup
            bot.set_weapon(slot_code, weapon_code, setup_data)
        -- elseif killbot_table.combat_properties.weapon == "monster-instakill" then
            -- do stuff
        end

        -- reset all bot timers if needed
        if killbot_table.combat_properties.next_hit_timer then
            killbot_table.combat_properties.next_hit_timer.primed = true
            killbot_table.combat_properties.next_hit_timer.timer:reset()
        end
    else
        warn("hey you broke something in ".. bot_name.. "'s killbot_table (killbot_table.combat_properties = nil)")
    end

    print("setupKillBotOnSpawn(", bot, "): resetting movement states")
    -- reset any movement states
    if killbot_table.movement then
        killbot_table.movement.moving = false
        killbot_table.movement.lingering = false
        killbot_table.movement.chasing = false
        killbot_table.movement.next_linger_delay.timer.primed = true
        killbot_table.movement.next_linger_delay.timer:reset()
        killbot_table.movement.next_position = nil
    end

    print("setupKillBotOnSpawn(", bot, "): resetting detection states")
    -- reset any detection states
    if killbot_table.detection then
        killbot_table.detection.detected_player = false
        killbot_table.detection.player_detected = nil
    end

    print("setupKillBotOnSpawn(", bot, "): resetting combat states")
    -- reset any combat states
    if killbot_table.combat then
        killbot_table.combat.attacking = false
    end

    -- configure bot properties
    bot.bot.set_behavior("BaseBehavior")

    print("setupKillBotOnSpawn(", bot, "): activating killbot loop")
    if killbot_table.runtime_loop then
        killbot_table.runtime_loop.currently_looping = true
    end

    startKillbotLoop(bot)
end

-- \\ Event functions
local function on_bot_spawned(bot: luauInstance)
    local bot_name = bot.name
    if current_killbots[bot_name] then
        print("on_bot_spawned(", bot, ")")
        setupKillBotOnSpawn(bot)
    end
end

local function on_bot_died(bot: luauInstance)
    local bot_name = bot.name
    if current_killbots[bot_name] then
        print("on_bot_died(", bot, ")")
        attemptToEndKillbotLoop(bot)
    end
end

local function on_bot_joined(bot: luauInstance)
    -- create the killbot
    print("on_bot_joined(", bot, ")")
    setupKillBotTable(bot)
    bot.set_model("mistake_mistake_set")
end

local function onPlayerSpawned(name: string)
    local player = players.get(name)
    if player then
        if player.is_bot() then
            on_bot_spawned(player)
        end
    else
        warn("player could not be referenced:", name)
    end
end

local function onPlayerDied(name, death_position, killer_data, stats_counted)
    local player = players.get(name)
    if player then
        if player.is_bot() then
            on_bot_died(player)
        end
    else
        warn("player could not be referenced:", name)
    end
end

local function onPlayerJoined(name)
    local player = players.get(name)
    if player then
        -- stuff
        if player.is_bot() then
            on_bot_joined(player)
        end
    else
        warn("player could not be referenced:", name)
    end
end

local function onPlayerLeft(name)
    print("player left:", name)
end

-- Runtime
-- \\ Events
-- \\\\ Run on_player_joined on players that are in the game before this autorun executes
for i, player in players.get_all() do
    local name = player.name
    onPlayerJoined(name)
end

on_player_spawned:Connect(onPlayerSpawned)
on_player_died:Connect(onPlayerDied)
on_player_joined:Connect(onPlayerJoined)
on_player_left:Connect(onPlayerLeft)

shared["killbot_module"] = killbot_module

return killbot_module