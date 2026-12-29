#pragma once

#include "preferences.hpp"

#include <bitset>
#include <vector>

// Pure rules of the Koolertron HCY-K016 profile. While it is enabled its keys own
// their fifteen actions, whatever a general reset, an import or a damaged
// settings.ini says. Files and windows are handled elsewhere.
namespace elite_pen::win {

inline std::optional<std::size_t> koolertron_slot(std::size_t action) {
    for (std::size_t slot = 0; slot < kKoolertronMap.size(); ++slot)
        if (static_cast<std::size_t>(kKoolertronMap[slot].action) == action) return slot;
    return std::nullopt;
}

inline std::size_t koolertron_action(std::size_t slot) {
    return static_cast<std::size_t>(kKoolertronMap[slot].action);
}

// A hand-edited or partly damaged profile falls back to the approved map, key by key.
inline void sanitize_koolertron_profile(KoolertronProfile& profile) {
    for (bool changed = true; changed;) {
        changed = false;
        for (std::size_t slot = 0; slot < profile.keys.size(); ++slot) {
            const auto binding = profile.keys[slot];
            if (!binding.virtual_key || binding == kKoolertronMap[slot].binding) continue;
            bool invalid = reserved_board_binding(binding);
            for (std::size_t other = 0; other < profile.keys.size(); ++other)
                invalid = invalid || (other != slot && profile.keys[other] == binding);
            if (!invalid) continue;
            profile.keys[slot] = kKoolertronMap[slot].binding;
            changed = true;
        }
    }
}

// Actions outside the profile that hold a combination the profile needs.
inline std::vector<std::size_t> koolertron_displaced(const Preferences& preferences,
                                                     const KoolertronProfile& profile) {
    std::vector<std::size_t> result;
    for (std::size_t action = 0; action < kHotkeyActionCount; ++action) {
        if (koolertron_slot(action) || !preferences.hotkeys[action].virtual_key) continue;
        for (std::size_t slot = 0; slot < profile.keys.size(); ++slot)
            if (hotkey_scopes_overlap(action, koolertron_action(slot)) &&
                profile.keys[slot] == preferences.hotkeys[action]) {
                result.push_back(action);
                break;
            }
    }
    return result;
}

// One binding per action and one action per combination: nothing is registered twice.
inline void apply_koolertron_profile(Preferences& preferences) {
    const auto& profile = preferences.koolertron;
    if (!profile.enabled) return;
    for (const auto action : koolertron_displaced(preferences, profile))
        preferences.hotkeys[action] = {};
    for (std::size_t slot = 0; slot < profile.keys.size(); ++slot)
        preferences.hotkeys[koolertron_action(slot)] = profile.keys[slot];
}

// The general shortcuts to return to. A value that is just the keypad's own map
// is not a general shortcut, so switching the profile off really frees its keys.
inline void remember_general_hotkeys(KoolertronProfile& profile,
        const std::array<HotkeyBinding, kHotkeyActionCount>& hotkeys) {
    for (std::size_t slot = 0; slot < profile.keys.size(); ++slot) {
        const auto action = koolertron_action(slot);
        const auto binding = hotkeys[action];
        const bool keypad = binding == kKoolertronMap[slot].binding || binding == profile.keys[slot];
        profile.general[slot] = keypad ? kDefaultHotkeys[action] : binding;
    }
}

// Installations that already use the map become a profile on their own. A shortcut
// missing from the file takes the map; one saved as 0,0 stays as the user left it.
inline bool infer_koolertron_profile(Preferences& preferences,
                                     const std::bitset<kHotkeyActionCount>& missing) {
    constexpr std::size_t kEnoughKeys = 8;
    std::size_t matches = 0;
    for (std::size_t slot = 0; slot < kKoolertronMap.size(); ++slot) {
        const auto action = koolertron_action(slot);
        const auto base = kKoolertronMap[slot].binding;
        if (base != kDefaultHotkeys[action] && preferences.hotkeys[action] == base) ++matches;
    }
    if (matches < kEnoughKeys) return false;
    KoolertronProfile profile;
    profile.configured = profile.enabled = profile.inferred = true;
    for (std::size_t slot = 0; slot < profile.keys.size(); ++slot)
        if (!missing[koolertron_action(slot)])
            profile.keys[slot] = preferences.hotkeys[koolertron_action(slot)];
    sanitize_koolertron_profile(profile);
    remember_general_hotkeys(profile, preferences.hotkeys);
    preferences.koolertron = profile;
    return true;
}

inline void enable_koolertron_profile(Preferences& preferences) {
    auto& profile = preferences.koolertron;
    if (!profile.enabled) remember_general_hotkeys(profile, preferences.hotkeys);
    profile.configured = profile.enabled = true;
    apply_koolertron_profile(preferences);
}

inline void disable_koolertron_profile(Preferences& preferences) {
    auto& profile = preferences.koolertron;
    if (!profile.enabled) return;
    profile.enabled = false;
    for (std::size_t slot = 0; slot < profile.keys.size(); ++slot)
        preferences.hotkeys[koolertron_action(slot)] = {};
    for (std::size_t slot = 0; slot < profile.keys.size(); ++slot) {
        const auto action = koolertron_action(slot);
        if (hotkey_binding_available(preferences.hotkeys, action, profile.general[slot]))
            preferences.hotkeys[action] = profile.general[slot];
    }
}

// Keys the user changed or switched off on purpose, in map order.
inline std::vector<std::size_t> koolertron_customized(const KoolertronProfile& profile) {
    std::vector<std::size_t> result;
    for (std::size_t slot = 0; slot < profile.keys.size(); ++slot)
        if (profile.keys[slot] != kKoolertronMap[slot].binding) result.push_back(slot);
    return result;
}

inline void restore_koolertron_map(Preferences& preferences) {
    for (std::size_t slot = 0; slot < kKoolertronMap.size(); ++slot)
        preferences.koolertron.keys[slot] = kKoolertronMap[slot].binding;
    enable_koolertron_profile(preferences);
}

inline void reset_general_hotkeys(Preferences& preferences) {
    preferences.hotkeys = kDefaultHotkeys;
    if (!preferences.koolertron.enabled) return;
    for (std::size_t slot = 0; slot < kKoolertronMap.size(); ++slot)
        preferences.koolertron.general[slot] = kDefaultHotkeys[koolertron_action(slot)];
    apply_koolertron_profile(preferences);
}

// An edit made in the shortcut list belongs to the profile while it is in charge.
inline void assign_hotkey(Preferences& preferences, std::size_t action, HotkeyBinding binding) {
    preferences.hotkeys[action] = binding;
    if (const auto slot = koolertron_slot(action); slot && preferences.koolertron.enabled)
        preferences.koolertron.keys[*slot] = binding;
}

// A file without a Koolertron section never replaces the profile of this computer.
// Returns whether the local profile was the one kept.
inline bool keep_local_koolertron(Preferences& imported, const Preferences& local) {
    const bool own_section = imported.koolertron.configured && !imported.koolertron.inferred;
    const bool keep = !own_section && local.koolertron.configured;
    if (keep) {
        imported.koolertron = local.koolertron;
        if (imported.koolertron.enabled)
            remember_general_hotkeys(imported.koolertron, imported.hotkeys);
    }
    imported.koolertron.inferred = false;
    apply_koolertron_profile(imported);
    return keep;
}

}  // namespace elite_pen::win
