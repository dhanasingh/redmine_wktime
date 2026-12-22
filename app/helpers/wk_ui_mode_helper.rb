# Modern / legacy rendering switch: the choice is stored per user in the
# database (Redmine UserPreference), defaulting to the modern rhr screens.
module WkUiModeHelper
  def wk_ui_mode
    pref = User.current&.preference
    value = pref.present? ? pref[:wk_ui_mode] : nil
    value.to_s == 'legacy' ? 'legacy' : 'modern'
  end

  def wk_ui_modern?
    wk_ui_mode == 'modern'
  end

  # The modern/legacy pair of the screen being rendered, nil when the screen
  # has no ERPmine classic counterpart.
  def wk_ui_pair
    WktimeHrLegacy.pair_for(request.path)
  end

  # The URL the switch lands on for the requested mode: the modern screen or
  # the ERPmine classic screen of the same feature.
  def wk_ui_mode_path(mode)
    pair = wk_ui_pair
    return request.path if pair.nil?

    mode == 'legacy' ? WktimeHrLegacy.legacy_url_for(pair[:modern], User.current) : pair[:modern]
  end
end
