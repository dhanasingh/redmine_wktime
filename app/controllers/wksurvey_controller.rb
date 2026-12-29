# ERPmine - ERP for service industry
# Copyright (C) 2011-  Adhi software pvt ltd
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

class WksurveyController < WkbaseController


  before_action :require_login
  before_action :init_survey_data
  before_action :validate_object_existence
  before_action :validate_permissions
  before_action :validate_survey_status

  accept_api_auth :index, :save_survey, :find_survey_for, :survey, :update_survey, :survey_result, :survey_response, :export
  menu_item :wksurvey
  menu_item :wkattendance, :only => :user_survey
  include WksurveyHelper

  def index
    sort_init [["status", "desc"], ["updated_at", "desc"]]

    sort_update "survey" => "#{WkSurvey.table_name}.name",
                "status" => "#{WkSurvey.table_name}.status",
                "updated_at" => "#{WkSurvey.table_name}.updated_at"

    surveys = surveyList(params)
    surveys = surveys.reorder(sort_clause)
    @survey_options = getSurveyFor
		respond_to do |format|
			format.html {
        @all_surveys = formPagination(surveys)
				render :layout => !request.xhr?
			}
			format.api{
        @entry_count = surveys.count
        setLimitAndOffset()
        @surveys = surveys
      }
			format.csv{
				headers = {name: l(:field_name), status: l(:field_status)}
				data = surveys.collect{|entry| {name: entry.name, status: getSurveyStatus.invert[entry.status]} }
				send_data(csv_export(headers: headers, data: data), type: "text/csv; header=present", filename: "survey.csv")
			}
		end
  end

  def edit
    getSurveyForType(params)
    @survey_options = getSurveyFor
    @survey = WkSurvey.find_or_initialize_by(id: params[:survey_id])
    if @survey.new_record?
      group = @survey.wk_survey_que_groups.build
      question = group.wk_survey_questions.build
      question.wk_survey_choices.build
    end
  end

  def save_survey
    @survey = params[:wksurvey] && params[:wksurvey][:id].present? ? WkSurvey.find(params[:wksurvey][:id]) : WkSurvey.new
    @survey.assign_attributes(survey_params(params[:wksurvey]))
    @survey.survey_for_type = nil if @survey.survey_for_type == ""

    @survey.wk_survey_que_groups.each do |group|
      group.wk_survey_questions.each do |question|
        question.survey = @survey
      end
    end
    # Avoid reloading grouped questions and losing edits.
    if @survey.wk_survey_questions.loaded?
      @survey.wk_survey_questions.each do |question|
        question.survey = @survey
      end
    end
    errMsg = ""

    #Validate Survey For before Save
    survey_for_id = @survey.survey_for_id
    survey_for = @survey.survey_for_type
    if survey_for_id.present? && survey_for.present? && !(survey_for.singularize.classify.constantize.where(id: survey_for_id).exists?)
      errMsg = l(:notice_surveyfor_unsuccessful) + "<br>"
    end

    if @survey.valid? && errMsg.blank?
      @survey.survey_attributes_from_params = params[:wksurvey]
      @survey.save
      resMsg = l(:notice_successful_update)
    else
      errMsg  = errMsg + @survey.errors.full_messages.join("<br>")
      resMsg = errMsg
    end

    respond_to do |format|
      format.html {
        if errMsg.blank?
          urlHash = {:surveyForType => survey_for, :surveyForID => survey_for_id }
          urlHash = get_survey_redirect_url(urlHash, params)
          redirect_to urlHash
          flash[:notice] = resMsg
        else
          flash[:error] = errMsg
          urlHash = { :project_id => params[:project_id], :controller => "wksurvey", :action => "edit", :survey_id => params[:survey_id], :surveyForType => survey_for, :surveyForID => params[:survey_for_id] }
          redirect_to urlHash
        end
      }
      format.api {
        if errMsg.blank?
          render :plain => resMsg, :layout => nil
        else
          @error_messages = resMsg.split("<br>")
          render :template => 'common/error_messages', :format => [:api], :status => :unprocessable_entity, :layout => nil
        end
      }
    end
  end

  def survey_params(params)
    params.permit(
      :id, :name, :survey_for_type, :survey_for_id, :status, :group_id,
      :recur, :recur_every, :is_review, :save_allowed, :hide_response, :use_points, :affect_billing,
      wk_survey_questions_attributes: [
        :id, :name, :is_reviewer_only, :is_mandatory, :not_in_report, :sort_order,
        :header, :footer, :question_type, :_destroy, :temp_id,
        :lft, :rgt,
        wk_survey_choices_attributes: [
          :id, :name, :points, :_destroy, :follow_up_temp_id, :follow_up_question_id
        ]
      ],
      wk_survey_que_groups_attributes: [
        :id, :name, :sort_order, :_destroy, :parent_id, :lft, :rgt,
        wk_survey_questions_attributes: [
          :id, :name, :is_reviewer_only, :is_mandatory, :not_in_report, :sort_order,
          :header, :footer, :question_type, :_destroy, :temp_id,
          :lft, :rgt,
          wk_survey_choices_attributes: [
            :id, :name, :points, :_destroy, :follow_up_temp_id, :follow_up_question_id
          ]
        ]
      ]
    )
  end

  def survey
    getSurveyForType(params)
    get_response_status(params[:survey_id], params[:response_id])
    reviewUsers = getReportUsers(User.current.id).pluck(:id)
    @isReview = @survey.is_review && ["C", "R"].include?(@response.try(:status)) && reviewUsers.include?(@response.try(:user_id))
    @isReviewed = @response.try(:status) == "R"

		respond_to do |format|
			format.html {
				render layout: action_name != "print_survey"
			}
			format.api{
      }
		end
  end

  def survey_response
    sort_init "id", "asc"

    sort_update "Response_By" => "CONCAT(U.firstname, U.lastname)",
                "Response_status" => "wk_statuses.status",
                "Response_date" => "status_date"

    getSurveyForType(params)
    response_entries = WkSurveyResponse.response_list(@survey, params[:groupName], @survey_perm, convertUsersIntoString(), @surveyForType)
    response_entries = response_entries.reorder(sort_clause)

		respond_to do |format|
			format.html {
        @response_entries = formPagination(response_entries)
				render :layout => !request.xhr?
			}
			format.api{
        @entry_count = response_entries.length
        setLimitAndOffset()
        @response_entries = response_entries
      }
		end
  end

  def update_survey
    errMsg = ""
    responseStatus = Array.new
	  total_points = 0.0
    if api_request? && params["wksurvey"].present?
      params[:survey_response_id] = params["wksurvey"]["id"]
      params[:survey_id] = params["wksurvey"]["survey_id"]
    end
    get_response_status(params[:survey_id], params[:survey_response_id])
    survey = WkSurvey.find(params[:survey_id])
    points = showSurveyPoints(params,params[:survey_id])
    if @response.blank? || @response.status == "O" || to_boolean(params[:isReview])
      if api_request? && params["wksurvey"].present?
        params.permit!
        resParams = (params["wksurvey"]).to_h
        {answers: "wk_survey_answers", reviews: "wk_survey_reviews"}.each{|key, attr| resParams[attr + "_attributes"] = resParams[key] || []; resParams.delete(key)}
        survey_response = @response.blank? ? WkSurveyResponse.new : WkSurveyResponse.find(@response.id)
        survey_response.assign_attributes(resParams)
        survey_response.ip_address = request.remote_ip
        del_answers = WkSurveyAnswer.where(id: params["deletedAnswers"]) if params["deletedAnswers"].present?
      else
        surveyAnswers = Array.new
        surveyReviews = Array.new
        if to_boolean(params[:isReview])
          survey_response = WkSurveyResponse.find(params[:survey_response_id])
          params.each do |param|
            if ((param.first).include? "survey_review_") && !(param.last).blank?
              questionID = (param.first).split("_")[2]
              surveyReviews << {user_id: User.current.id, survey_question_id: questionID, survey_response_id: params[:survey_response_id], comment_text: param.last}
            end
          end
          del_answers = WkSurveyAnswer.where(survey_question_id: params[:reviewerOnlyQuestions].split(","), survey_response_id: params[:survey_response_id].to_s)
          del_reviews = WkSurveyReview.where(survey_response_id: params[:survey_response_id].to_s)
        else
          if @response.blank?
            survey_response = WkSurveyResponse.new
            survey_response.user_id = User.current.id
            survey_response.survey_id = params[:survey_id]
            survey_response.survey_for_id = params[:surveyForID] unless params[:surveyForID].blank?
            survey_response.survey_for_type = params[:surveyForType] unless params[:surveyForType].blank?
          else
            survey_response = WkSurveyResponse.find(@response.id)
            del_answers = WkSurveyAnswer.where(survey_response_id: @response.id.to_s)
          end
          survey_response.ip_address = request.remote_ip
        end
        params.each do |choice_nameVal|
          if ((choice_nameVal.first).include? "survey_sel_choice") && !(choice_nameVal.last).blank?
            sel_ids = (choice_nameVal.first).split("_")
            questionID = sel_ids[3]
            questionTypeName = "question_type_" + questionID
            questionType = params[questionTypeName]
            survey_choice_id = (["RB","CB"].include? questionType) && choice_nameVal.last.to_i > 0 ? choice_nameVal.last : nil
            choice_text = (["TB","MTB"].include? questionType) ? choice_nameVal.last : nil

            parent_choice_idx = sel_ids.index { |s| s.start_with?('p') } if sel_ids.length > 4
            if parent_choice_idx
              parent_choice_val = sel_ids[parent_choice_idx][1..-1]
              if parent_choice_val.present? && parent_choice_val.to_i > 0
                if ["TB", "MTB"].include?(questionType)
                  survey_choice_id = parent_choice_val
                elsif ["RB", "CB"].include?(questionType)
                  choice_text = parent_choice_val
                end
              end
            end

            if survey.use_points?
              sel_survey_choice_id =  
                  if ["RB", "CB"].include?(questionType) && survey_choice_id
                    survey_choice_id
                  elsif ["TB", "MTB"].include?(questionType)
                    params["hdn_survey_select_choice_#{questionID}"]
                  end

              if sel_survey_choice_id.present?
                choice = WkSurveyChoice.find_by(id: sel_survey_choice_id)
                survey_points = choice.try(:points) || nil
              else
                survey_points = nil
              end

              total_points += survey_points.to_f if survey_points.present?
            end
            surveyAnswers << {survey_question_id: questionID, survey_choice_id: survey_choice_id, points: survey_points, choice_text: choice_text} if to_boolean(params["isReviewerOnly_"+ questionID]) || params[:isReview] == "false"
          end

          # Assign total points
          survey_response.total_points = total_points
        end
        survey_response.wk_survey_answers_attributes = surveyAnswers
        survey_response.wk_survey_reviews_attributes = surveyReviews
      end

      #Response status
      if params[:commit] == "Submit"
        status = to_boolean(params[:isReview]) ? "R" : "C"
      else
        status = to_boolean(params[:isReview]) ? "C" : "O"
      end
      responseStatus << {status: status, status_date: Time.now, status_for_type: 'WkSurveyResponse'} if @response.try(:status) != status
      survey_response.wk_statuses_attributes = responseStatus

      if survey_response.valid? && (!surveyAnswers.blank? || !surveyReviews.blank? || api_request?)
        del_answers.destroy_all if !del_answers.blank?
        del_reviews.destroy_all if !del_reviews.blank?
        if survey_response.save && params[:commit] == "Submit" && !to_boolean(params[:isReview]) && @response.try(:status) != "C"
          Webhook.trigger(survey.event_name('filled'), survey)
        end
        params[:saved_survey_response_id] = survey_response.id
      end
    end

    respond_to do |format|
      format.html {
        if @response.blank? || @response.status == "O" || to_boolean(params[:isReview])
          if survey_response.valid? && (!surveyAnswers.blank? || !surveyReviews.blank?) && survey_response.errors.blank?
            flash[:notice] = l(:notice_successful_update)
          else
            flash[:error] = survey_response.errors.full_messages.join("<br>")
            flash[:error] += l(:notice_unsuccessful_save) if surveyAnswers.blank?
          end
          urlHash = {:surveyForType => survey_response.survey_for_type, :surveyForID => survey_response.survey_for_id}
          urlHash = get_survey_redirect_url(urlHash, params)
          redirect_to urlHash
        else
          render_404
          return false
        end
      }
      format.api {
        if survey_response&.valid?
          render :plain => l(:notice_successful_update), :layout => nil
        elsif survey_response.present?
          resMsg = survey_response.errors.full_messages.join("<br>")
          resMsg += l(:notice_unsuccessful_save) if surveyAnswers.blank?
          @error_messages = resMsg.split("<br>")
          render :template => 'common/error_messages', :format => [:api], :status => :unprocessable_entity, :layout => nil
        else
          @error_messages = [l(:notice_file_not_found)]
          render :template => 'common/error_messages', :format => [:api], :status => 404, :layout => nil
        end
      }
    end
  end

  def update_status

    responseStatus = Array.new
    survey_response = WkSurveyResponse.find(params[:survey_response_id])
    get_response_status(params[:survey_id], params[:survey_response_id])
    if @response.blank? || (!@response.blank? && @response.status != params[:response_status])
      responseStatus << {status: params[:response_status], status_date: Time.now, status_for_type: "WkSurveyResponse"}
    end
    survey_response.wk_statuses_attributes = responseStatus

    if survey_response.valid? && !responseStatus.blank?
      survey_response.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = survey_response.errors.full_messages.join("<br>")
      flash[:error] += l(:notice_unsuccessful_save) if responseStatus.blank?
    end

    urlHash = {:controller => controller_name, :action => "index", :surveyForType => survey_response.survey_for_type}
    urlHash = get_survey_redirect_url(urlHash, params)
    redirect_to urlHash
  end

  def survey_result
    @survey_result_Entries = WkSurveyQuestion.where("wk_survey_questions.survey_id = #{params[:survey_id]} AND wk_survey_questions.question_type NOT IN ('TB', 'MTB') AND wk_survey_questions.not_in_report = #{booleanFormat(false)}").select("wk_survey_questions.survey_id, wk_survey_questions.id, wk_survey_questions.name AS question_name")
    .order("wk_survey_questions.survey_id, wk_survey_questions.id")

    # Load all reportable questions grouped by their survey group, in survey order
    questions = @survey.wk_survey_questions
      .includes(:wk_survey_que_group, :wk_survey_choices)
      .where(not_in_report: false)
      .order("wk_survey_questions.lft, wk_survey_questions.id")
    
    @all_questions_map = questions.index_by(&:id)
    @survey_grouped_questions = questions.group_by(&:wk_survey_que_group)

    @survey_txt_questions = WkSurvey.surveyTextQuestion(params[:survey_id])
    txt_answers= WkSurvey.getTextAnswer(params[:survey_id], params[:surveyForType])
    isAdmin = (@survey_perm)
    if @survey.recur?
      txt_answers = txt_answers.currentRespTxtAnswer if params[:groupName].blank? && isAdmin
      txt_answers = txt_answers.responsedTextAnswer(params[:groupName]) if params[:groupName].present? && isAdmin

      groupName = params[:groupName].present? ? params[:groupName] : getResponseGroup.last
      @groupClosedDate = WkSurveyResponse.getClosedDate(groupName)
      txt_answers = txt_answers.responsedTextAnswer(groupName) if !isAdmin
    end
    @survey_txt_answers = txt_answers

    question_type_map = @survey.wk_survey_questions.pluck(:id, :question_type).to_h
    question_choices_map = Hash.new { |h, k| h[k] = [] }
    WkSurveyChoice.joins(:survey_question).where(wk_survey_questions: { survey_id: params[:survey_id] })
      .pluck(:survey_question_id, :id).each { |qid, cid| question_choices_map[qid.to_i] << cid.to_i }

    answer_scope = WkSurveyAnswer.joins(:survey_response)
      .where('wk_survey_responses.survey_id = ?', params[:survey_id])
    if params[:surveyForType].present?
      answer_scope = answer_scope.where('wk_survey_responses.survey_for_type = ?', params[:surveyForType])
    else
      answer_scope = answer_scope.where('wk_survey_responses.survey_for_type IS NULL')
    end
    if @survey.recur?
      if params[:groupName].present?
        answer_scope = answer_scope.where('wk_survey_responses.group_name = ?', params[:groupName])
      elsif isAdmin
        answer_scope = answer_scope.where('wk_survey_responses.group_name IS NULL')
      else
        answer_scope = answer_scope.where('wk_survey_responses.group_name = ?', getResponseGroup.last)
      end
    end

    @responses_by_selection = {}
    answer_scope.pluck(:survey_question_id, :survey_choice_id, :survey_response_id, :choice_text).each do |qid, cid, rid, ct|
      qtype = question_type_map[qid.to_i]
      
      parent_choice_id = if ['TB', 'MTB'].include?(qtype)
        cid.present? ? cid.to_i : nil
      else
        (ct.present? && ct.to_s =~ /\A\d+\z/) ? ct.to_s.to_i : nil
      end
      
      if ['TB', 'MTB'].include?(qtype)
        # For Text questions, every hidden choice row representing a follow-up link is considered selected if answered.
        (question_choices_map[qid.to_i] || []).each do |choice_id|
          key = [qid.to_i, parent_choice_id, choice_id.to_i]
          @responses_by_selection[key] ||= Set.new
          @responses_by_selection[key] << rid.to_i
        end
      else
        # For Choice questions, the selected choice is in survey_choice_id
        key = [qid.to_i, parent_choice_id, cid.present? ? cid.to_i : nil]
        @responses_by_selection[key] ||= Set.new
        @responses_by_selection[key] << rid.to_i
      end
    end

  end

  def graph
    data = get_Graph_data
    if data
      render :json => data
    else
      render_404
    end
  end

  def find_survey_for

    surveyForID = params[:surveyForID].to_i
    surveyFor = params[:method] == "search" ? "%" + params[:surveyForID] + "%" : nil
    data = Hash.new
    data = []
    case params[:surveyFor]
    when "Project"
      result = Project.where("id = ? OR LOWER(name) LIKE LOWER(?)", surveyForID, surveyFor)
      result.each do  |r|
          data << {id: r.id, label: "Project #" + r.id.to_s + ": " + r.name, value: r.id}
      end

    when "WkAccount"
      result = WkAccount.where("account_type = 'A' AND (id = ? OR LOWER(name) LIKE LOWER(?))", surveyForID, surveyFor)
      result.each do  |r|
          data << {id: r.id, label: "Account #" + r.id.to_s + ": " + r.name, value: r.id}
      end

    when "WkCrmContact"
      sql = "SELECT C.first_name, C.last_name, C.id FROM wk_crm_contacts AS C
          LEFT JOIN wk_leads AS L ON L.contact_id = C.id " + get_comp_condition('L') +
          " WHERE (L.status = 'C' OR L.contact_id IS NULL) AND C.contact_type = 'C' " + get_comp_condition('wk_crm_contacts')
      surveyForIDSql = " AND (C.id = #{surveyForID})"
      surveyForSql = " AND (C.id = #{surveyForID} OR LOWER(C.first_name) LIKE LOWER('#{surveyFor}') OR LOWER(C.last_name) LIKE LOWER('#{surveyFor}'))" unless surveyFor.blank?
      sql += params[:method] == "search" ? surveyForSql : surveyForIDSql
      result = WkCrmContact.find_by_sql(sql)
      result.each do  |r|
          data << {id: r.id, label: "Contact #" + r.id.to_s + ": " + r.first_name + " " + r.last_name, value: r.id}
      end

    when "User"
      result = User.all
      surveyForIDSql = " (id = #{surveyForID})"
      surveyForSql = " (id = #{surveyForID} OR LOWER(firstname) LIKE LOWER('#{surveyFor}') OR LOWER(lastname) LIKE LOWER('#{surveyFor}'))" unless surveyFor.blank?
      result = result.where(params[:method] == "search" ? surveyForSql : surveyForIDSql)

      result.each do  |r|
          data << {id: r.id, label: "User #" + r.id.to_s + ": " + r.firstname + " " + r.lastname, value: r.id}
      end

    else
      call_hook(:find_survey_for, data: data, surveyForID: surveyForID, surveyFor: surveyFor, method: params[:method])
    end

    render :json => data
  end

  def email_user

    errMsg = ""
    survey_id = params[:survey_id]
    @survey = WkSurvey.find(survey_id)
    url = url_for(:controller => "wksurvey", :action => "survey", :survey_id => survey_id, :tab => "wksurvey", id: survey_id)
    defaultNotes = l(:label_survey_email_notes)
    email_notes = params[:email_notes] + "\n\n" + defaultNotes + "\n" + url  + "\n\n" + l(:label_redmine_administrator)

    if params[:includeUserGroup] == "true"
      users = @survey.survey_for_type == 'User' && @survey.survey_for_id.present? ? User.where(id: @survey.survey_for_id) : WkSurvey.getMailUsers(params[:user_group])
      users.distinct.each do |user|
        WkUserNotification.userNotification(user.id, @survey, "fillSurvey") if WkNotification.notify("fillSurvey")
        errMsg += sent_emails(l(:label_survey_reminder) + "_" + @survey.name, user.language, user.mails, email_notes).to_s
      end
    end
    if params[:additional_emails].present?
        params[:additional_emails].each do |email|
            errMsg += sent_emails(l(:label_survey_reminder), nil, email, email_notes).to_s
        end
    end
    errMsg = "ok" if errMsg.blank?
    render :plain => errMsg
  end

  def destroy
    survey = WkSurvey.find(params[:survey_id].to_i)
    if survey.destroy
      flash[:notice] = l(:notice_successful_delete)
    else
      flash[:error] = survey.errors.full_messages.join("<br>")
    end
    urlHash = {:surveyForType => params[:surveyForType], :surveyForID => params[:surveyForID] }
    urlHash = get_survey_redirect_url(urlHash, params)
    redirect_to urlHash
  end

  def formPagination(entries)
    @entry_count = entries.length
    setLimitAndOffset()
    entries = entries.limit(@limit).offset(@offset)
    entries
  end

  def setLimitAndOffset
    if api_request?
      @offset, @limit = api_offset_and_limit
      if !params[:limit].blank?
        @limit = params[:limit]
      end
      if !params[:offset].blank?
        @offset = params[:offset]
      end
    else
      @entry_pages = Paginator.new @entry_count, per_page_option, params["page"]
      @limit = @entry_pages.per_page
      @offset = @entry_pages.offset
      @offset
    end
  end

  def user_survey
    index
  end

  def get_survey(survey_id, isEditSurvey)
    survey = isEditSurvey ? WkSurvey.all : get_survey_with_userGroup(survey_id)
    survey = survey.where(id: survey_id) unless survey_id.blank?
    @survey = survey.first
  end

  def get_response_status(survey_id, response_id)
    getSurveyForType(params)
    @response = WkSurveyResponse.getCurrentResponse(@survey.id, response_id, @surveyForID, @surveyForType)
  end

  def close_current_response
    group_date = Time.now
    grp_name = params[:grp_name].present? ? params[:grp_name] : group_date.strftime("%Y-%m-%d %H:%M:%S").to_s
    updatedCount = WkSurveyResponse.updateRespGrp(params[:survey_id], group_date, grp_name)
    redirect_to controller: controller_name, action: "index"

    if updatedCount > 0
      flash[:notice] = l(:notice_successful_close)
    else
      flash[:error] = l(:error_no_record)
    end
  end

  def print_survey_result
    survey_result
    render :action => "print_survey_result", :layout => false
  end

  def print_survey
    survey
  end

  def check_permission
    render_404 if @survey.blank? || @survey.hide_response
  end

	def ItemLabel
		l(:label_survey)
	end

	def newItemLabel
		l(:label_new_survey)
	end

	def editItemLabel
		l(:label_edit_survey)
	end

	def surveyResponseLabel
		l(:label_survey_response)
	end

  def surveyForLabel
		l(:label_survey_for)
	end

	def export
		getSurveyForType(params)
    get_response_status(params[:survey_id], params[:response_id])
		respond_to do |format|
			format.pdf {
				send_data(survey_response_pdf(@survey, @response),
					type: 'application/pdf',
					filename: "survey_response_#{@survey.name.parameterize}.pdf")
			}
		end
	end

	def survey_response_pdf(survey, response)
		title = survey.name
		pdf = ITCPDF.new(current_language)
		pdf.SetTitle(title)
		pdf.add_page
		page_width = pdf.get_page_width
		left_margin = pdf.get_original_margins['left']
		right_margin = pdf.get_original_margins['right']
		table_width = page_width - right_margin - left_margin

		# ── Title ──
		pdf.set_fill_color(236, 240, 241)
		pdf.SetTextColor(0, 0, 0)
		pdf.SetFontStyle('B', 16)
		pdf.RDMMultiCell(table_width, 12, title, 0, 'C')
		pdf.SetTextColor(0, 0, 0)
		pdf.ln(6)

		label_width = 45
		value_width = table_width - label_width
		meta_row_height = 8

		# Resident Name
		resident_name = ""
		if response.present? && response.survey_for_id.present? && response.survey_for_type.present?
			begin
				survey_for_entity = response.survey_for_type.constantize.find_by(id: response.survey_for_id)
				resident_name = survey_for_entity.name if survey_for_entity.present?
			rescue StandardError
				resident_name = ""
			end
		end

		# Response By (respondent user name)
		response_by = ""
		if response.present? && response.user.present?
			response_by = response.user.name
		end

		# Response Date
		response_date = ""
		if response.present? && response.current_status.present?
			response_date = response.current_status.status_date.strftime("%Y-%m-%d")
		end

		# Draw metadata table
		pdf.set_fill_color(236, 240, 241)
		pdf.set_draw_color(189, 195, 199)

		[[l(:label_resident), resident_name],
		 [l(:label_response_by), response_by],
		 [l(:label_response_date), response_date]].each do |label, value|
			pdf.SetFontStyle('B', 10)
			pdf.RDMCell(label_width, meta_row_height, "  " + label, 1, 0, 'L', 1)
			pdf.SetFontStyle('', 10)
			pdf.set_fill_color(255, 255, 255)
			pdf.RDMCell(value_width, meta_row_height, "  " + value.to_s, 1, 1, 'L', 1)
			pdf.set_fill_color(236, 240, 241)
		end

		pdf.set_draw_color(0, 0, 0)
		pdf.ln(8)

		# ── Group questions by their survey group ──
		questions_by_group = survey.wk_survey_questions
			.includes(:wk_survey_que_group, :wk_survey_choices, :wk_survey_answers)
			.order("wk_survey_questions.id")
			.group_by { |q| q.wk_survey_que_group }

		row_height = 7
		pts_width = 25
		q_label_width = 85
		q_answer_width = table_width - q_label_width - pts_width
		question_index = 0
		grand_total_points = 0.0

		questions_by_group.each do |group, questions|
			# ── Group heading ──
			if group.present? && group.name.present?
			  pdf.set_fill_color(230, 230, 230)
				pdf.SetFontStyle('B', 11)
				pdf.set_line_width(0.3)
				pdf.RDMCell(table_width, row_height + 3, "  " + group.name, 1, 1, 'L', 1)
				pdf.set_line_width(0.2)
				pdf.SetTextColor(0, 0, 0)
			end

			questions.each do |question|
				question_index += 1

				# Get the answer for this question and response
				answers = response.present? ? response.wk_survey_answers.where(survey_question_id: question.id) : []

				answer_text = ""
				question_points = nil
				if ["RB", "CB"].include?(question.question_type)
					selected_choices = answers.map do |ans|
						choice = question.wk_survey_choices.find { |c| c.id == ans.survey_choice_id }
						question_points = (question_points || 0) + ans.points.to_f if ans.points.present?
						choice&.name
					end.compact
					answer_text = selected_choices.join(", ")
				elsif ["TB", "MTB"].include?(question.question_type)
					answer_text = answers.first&.choice_text || ""
					question_points = answers.first&.points.to_f if answers.first&.points.present?
				end

				grand_total_points += question_points if question_points.present?

				# Alternating row colors
				if question_index.even?
					pdf.set_fill_color(245, 248, 250)
				else
					pdf.set_fill_color(255, 255, 255)
				end

				q_text = question.name.to_s
				a_text = answer_text.to_s
				pts_text = question_points.present? ? ('%.2f' % question_points) : ""

				pdf.SetFontStyle('', 9)
				q_height = pdf.get_string_height(q_label_width, q_text)
				a_height = pdf.get_string_height(q_answer_width, a_text)
				cell_height = [q_height, a_height, row_height].max

				# Save current position
				start_x = pdf.get_x
				start_y = pdf.get_y

				# Draw question cell
				pdf.RDMMultiCell(q_label_width, cell_height, "  " + q_text, 'LTB', 'L', true)

				# Move to answer column
				pdf.set_xy(start_x + q_label_width, start_y)
				pdf.RDMMultiCell(q_answer_width, cell_height, "  " + a_text, 'TB', 'L', true)

				# Move to points column
				pdf.set_xy(start_x + q_label_width + q_answer_width, start_y)
				pdf.SetFontStyle('B', 10)
				pdf.SetTextColor(41, 128, 185)
				pdf.RDMCell(pts_width, cell_height, pts_text, 'RTB', 1, 'R', true)
				pdf.SetTextColor(0, 0, 0)
			end

			pdf.ln(3)
		end

		# ── Total Points row (only if survey uses points) ──
		if response.present? && survey.use_points?
			pdf.ln(2)
			pdf.set_fill_color(230, 230, 230)
			pdf.SetFontStyle('B', 10)
			pdf.RDMCell(table_width - pts_width, row_height + 2, "  " + l(:label_total) + " " + l(:label_points), 0, 0, 'R', 1)
			pdf.RDMCell(pts_width, row_height + 2, ('%.2f' % grand_total_points) + "  ", 0, 1, 'R', 1)
			pdf.SetTextColor(0, 0, 0)
		end

		pdf.Output
	end

  private

  def init_survey
    @survey_ctrl = "wksurvey"
  end

    # ========== OVERRIDABLE PERMISSION METHODS ==========
  def check_view_perm
    validateERPPermission("E_SUR")
  end

  def check_manage_perm
    validateERPPermission("E_SUR")
  end

  # ========== CONTEXT LOADING ==========
  def init_survey_data
    init_survey
    @survey_perm = check_manage_perm
    # Project
    if params[:project_id].present?
      project_id = get_project_id(params[:project_id])
      if project_id.present?
        find_project_by_project_id
      else
        @invalid_project = true
      end
    end

    if !params[:id].blank? && !@project.blank?
      @survey = WkSurvey.where(:id => params[:id])
      @invalid_survey = true if @survey.blank?
    end
    # Survey
   
    if params[:survey_id].present? && params[:project_id].blank?
      @survey = WkSurvey.find_by(id: params[:survey_id])
      @invalid_survey = true if @survey.nil?
    end

    # Contact/Account
    if params[:contact_id].present? && params[:project_id].blank?
      @contact = WkCrmContact.find_by(id: params[:contact_id])
      @invalid_contact = true if @contact.nil?
    end
    
    if params[:account_id].present? && params[:project_id].blank?
      @account = WkAccount.find_by(id: params[:account_id])
      @invalid_account = true if @account.nil?
    end

    # Supervisor flag (from original)
    @allow_supervisor = (action_name == "survey" && params[:response_id].present?)

    # Additional data
    if @survey.present?
      @survey_with_user_group = get_survey_with_userGroup(@survey.id, @allow_supervisor)
      @closed_response = getResponseGroup(@survey.id) if @survey.recur?
    end

    # Legacy variables
    @surveyForType = params[:surveyForType] || @survey&.survey_for_type
    @surveyForID = params[:surveyForID] || @survey&.survey_for_id
    getSurveyForType(params) if respond_to?(:getSurveyForType, true)
  end

  # ========== OBJECT EXISTENCE ==========
  def validate_object_existence
    if @invalid_project || @invalid_survey || @invalid_contact || @invalid_account
      render_404 and return false
    end

    if params[:project_id].present? && @project.present?
      unless User.current.allowed_to?(:view_survey, @project)
        render_403 and return false
      end
    end
    
    true
  end

  # ========== PERMISSION VALIDATION ==========
  def validate_permissions
    return true if action_name == "graph"

    unless showSurvey
      render_403
      return  
    end

    if ["edit", "save_survey"].include?(action_name)
      unless check_manage_perm
        render_403
        return  
      end
    end

    true
  end

  # ========== STATUS VALIDATION ==========
  def validate_survey_status
    return true if @survey.blank?

    # Original status checks (using exact original array)
    edit_actions_for_status = ["edit","survey_response","survey_result", "print_survey_result, update_survey"]
    
    # Condition 1: email_user and update_survey
    if ["email_user", "update_survey"].include?(action_name)
      unless @survey.status == "O"
        render_404 and return false
      end
    end

    # Condition 2: survey_response
    if action_name == "survey_response"
      if @survey_with_user_group.blank? && !check_manage_perm
        render_404 and return false
      end
    end

    # Condition 3: survey_result
    if action_name == "survey_result"
      unless @survey.status == "C" || check_manage_perm || @closed_response.present?
        render_404 and return false
      end
    end

    # Condition 4: survey
    if action_name == "survey"
      unless ["O", "C"].include?(@survey.status)
        render_404 and return false
      end
    end

    true
  end


  def getSurveyFor
    survey_types = {
        "" => '',
        l(:label_project) => 'Project',
        l(:label_accounts) => 'WkAccount',
        l(:label_contact) => 'WkCrmContact',
        l(:label_user) => 'User'
    }
    survey_types
  end
end
