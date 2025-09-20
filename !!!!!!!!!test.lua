-- GameSense Anti-Aim - Исправлено для работы с Left/Right
-- Использует Body Yaw с "Left"/"Right" вместо числовых значений

local ui_get, ui_set, ui_reference = ui.get, ui.set, ui.reference
local client_set_event_callback = client.set_event_callback
local client_current_threat = client.current_threat
local entity_get_local_player, entity_get_origin = entity.get_local_player, entity.get_origin
local entity_is_alive = entity.is_alive
local globals_tickcount = globals.tickcount
local math_random, math_sqrt, math_max, math_min = math.random, math.sqrt, math.max, math.min

-- Get UI References
local function get_aa_references()
    local refs = {}
    
    local success, error_msg = pcall(function()
        refs.enabled = ui_reference("AA", "Anti-aimbot angles", "Enabled")
        refs.pitch = ui_reference("AA", "Anti-aimbot angles", "Pitch") 
        refs.yaw_base = ui_reference("AA", "Anti-aimbot angles", "Yaw base")
        refs.yaw, refs.yaw_slider = ui_reference("AA", "Anti-aimbot angles", "Yaw")
        refs.body_yaw, refs.body_yaw_slider = ui_reference("AA", "Anti-aimbot angles", "Body yaw")
    end)
    
    if not success then
        print("[AA] ERROR getting references: " .. tostring(error_msg))
    end
    
    return refs
end

local aa_refs = get_aa_references()

-- Script state
local current_side = "Right" -- "Right" or "Left"
local next_switch_tick = 0
local yaw_offset = 35 -- Основное значение yaw offset
local debug_counter = 0
local last_switch_tick = 0

-- Calculate dynamic yaw offset based on threat
local function calculate_yaw_offset()
    local local_player = entity_get_local_player()
    if not local_player or not entity_is_alive(local_player) then
        return 35 -- Default value
    end
    
    local threat = client_current_threat()
    if not threat or not entity_is_alive(threat) then
        return math_random(25, 45) -- Random when no threat
    end
    
    local local_origin = {entity_get_origin(local_player)}
    local threat_origin = {entity_get_origin(threat)}
    
    if not local_origin[1] or not threat_origin[1] then
        return 35
    end
    
    -- Distance calculation  
    local dx = local_origin[1] - threat_origin[1]
    local dy = local_origin[2] - threat_origin[2]
    local distance = math_sqrt(dx*dx + dy*dy)
    
    -- Yaw offset based on distance
    if distance > 1500 then
        return math_random(20, 30)
    elseif distance > 1000 then
        return math_random(25, 35)  
    elseif distance > 500 then
        return math_random(30, 40)
    else
        return math_random(35, 45)
    end
end

-- Apply AA settings - ПРАВИЛЬНЫЙ СПОСОБ для GameSense
local function apply_aa_settings(side, offset)
    if not aa_refs.enabled or not aa_refs.body_yaw then
        print("[AA] ERROR: Critical UI references missing!")
        return false
    end
    
    local success = pcall(function()
        -- Основные настройки AA
        ui_set(aa_refs.enabled, true)
        ui_set(aa_refs.pitch, "Down")
        ui_set(aa_refs.yaw_base, "At targets")
        ui_set(aa_refs.yaw, "180")
        
        -- Устанавливаем yaw offset
        if aa_refs.yaw_slider then
            ui_set(aa_refs.yaw_slider, offset)
        end
        
        -- ГЛАВНОЕ: устанавливаем Body Yaw на Left/Right
        ui_set(aa_refs.body_yaw, side)  -- "Left" или "Right"
        
        -- Дополнительные настройки body yaw
        if aa_refs.body_yaw_slider then
            ui_set(aa_refs.body_yaw_slider, 0)
        end
    end)
    
    if success then
        print(string.format("[AA] ✓ APPLIED: Side=%s, Offset=%.1f°", side, offset))
        return true
    else
        print("[AA] ERROR: Failed to apply settings!")
        return false
    end
end

-- Main createmove function
local function on_createmove(cmd)
    debug_counter = debug_counter + 1
    
    local local_player = entity_get_local_player()
    if not local_player or not entity_is_alive(local_player) then
        return
    end
    
    local current_tick = globals_tickcount()
    
    -- Debug info каждые 2 секунды
    if debug_counter % 128 == 0 then
        print(string.format("[AA] ALIVE: Tick %d, Next switch %d, Side %s, Calls %d", 
            current_tick, next_switch_tick, current_side, debug_counter))
    end
    
    -- Проверяем нужно ли переключить сторону
    if current_tick >= next_switch_tick then
        -- Переключаем сторону
        current_side = current_side == "Right" and "Left" or "Right"
        
        -- Вычисляем новый yaw offset
        yaw_offset = calculate_yaw_offset()
        
        -- Применяем настройки
        local applied = apply_aa_settings(current_side, yaw_offset)
        
        if applied then
            -- Устанавливаем следующий тик переключения (1-3 секунды)
            local delay = math_random(64, 192) 
            next_switch_tick = current_tick + delay
            last_switch_tick = current_tick
            
            print(string.format("[AA] SWITCHED to %s (offset %.1f°), next in %d ticks (%.1fs)", 
                current_side, yaw_offset, delay, delay/64))
        else
            -- Если не удалось применить, попробуем через короткое время
            next_switch_tick = current_tick + 16
        end
    end
end

-- Paint function для отображения информации
local function on_paint()
    local current_tick = globals_tickcount()
    local ticks_left = math_max(0, next_switch_tick - current_tick)
    local seconds_left = ticks_left / 64.0
    
    -- Main info
    local info = string.format("AA Side: %s | Offset: %.1f° | Switch in: %.1fs", 
        current_side, yaw_offset, seconds_left)
    renderer.text(10, 100, 255, 255, 255, 255, "c-", 0, info)
    
    -- Debug info
    local debug_info = string.format("Tick: %d | Calls: %d | Last switch: %d", 
        current_tick, debug_counter, last_switch_tick)
    renderer.text(10, 120, 0, 255, 0, 255, "c-", 0, debug_info)
    
    -- References check
    local refs_status = string.format("Refs: %s | Body Yaw: %s | Yaw Slider: %s", 
        aa_refs.enabled and "OK" or "FAIL",
        aa_refs.body_yaw and "OK" or "FAIL",
        aa_refs.yaw_slider and "OK" or "FAIL")
    renderer.text(10, 140, 255, 255, 0, 255, "c-", 0, refs_status)
    
    -- Current settings check
    if aa_refs.body_yaw and aa_refs.yaw_slider then
        local current_body_yaw = ui_get(aa_refs.body_yaw)
        local current_yaw_slider = ui_get(aa_refs.yaw_slider)
        local settings_info = string.format("Current: Body=%s, Yaw=%.1f", 
            tostring(current_body_yaw), current_yaw_slider)
        renderer.text(10, 160, 255, 0, 255, 255, "c-", 0, settings_info)
    end
end

-- Initialize
local function init()
    local current_tick = globals_tickcount()
    
    -- Проверяем все ли references найдены
    local refs_ok = aa_refs.enabled and aa_refs.body_yaw and aa_refs.yaw_slider
    
    print("[AA] GameSense Anti-Aim Left/Right Version")
    print(string.format("[AA] References status: %s", refs_ok and "ALL OK" or "MISSING SOME"))
    print(string.format("[AA] Enabled: %s", aa_refs.enabled and "OK" or "MISSING"))
    print(string.format("[AA] Body Yaw: %s", aa_refs.body_yaw and "OK" or "MISSING"))  
    print(string.format("[AA] Yaw Slider: %s", aa_refs.yaw_slider and "OK" or "MISSING"))
    
    if not refs_ok then
        print("[AA] CRITICAL: Some UI references are missing! Script may not work properly.")
        return
    end
    
    -- Устанавливаем начальные значения
    current_side = math_random() > 0.5 and "Right" or "Left"
    yaw_offset = calculate_yaw_offset()
    next_switch_tick = current_tick + math_random(32, 64)
    
    print(string.format("[AA] Starting with %s side, offset %.1f°", current_side, yaw_offset))
    print(string.format("[AA] First switch at tick %d", next_switch_tick))
    
    -- Применяем начальные настройки
    apply_aa_settings(current_side, yaw_offset)
end

-- Event callbacks
client_set_event_callback("createmove", on_createmove)
client_set_event_callback("paint", on_paint)

-- Initialize
init()

print("[AA] Script initialization completed!")