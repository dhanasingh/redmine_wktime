# frozen_string_literal: true

# Answers the settings page's *Generate new token* button with a fresh MCP
# access token. The token is not stored here: the settings form carries it as
# settings[wktime_mcp_token], so the button never changes a setting behind the
# form's back and the administrator still clicks Apply to keep it.
class WkmcpTokenController < ApplicationController
  before_action :require_admin

  def create
    render :json => { :token => WktimeMcp.generate_token }
  end
end
