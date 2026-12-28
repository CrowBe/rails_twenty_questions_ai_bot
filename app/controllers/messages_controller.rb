class MessagesController < ApplicationController
  before_action :check_authenticated

  def index
    load_game
  end

  def start
    load_game
    if @game.started? || @game.finished?
      return respond_with_game
    end

    ask_bot!(user_content: Game::START_SIGNAL, persist_user_message: false)
  end

  def create
    load_game

    if @game.idle?
      return start
    end

    if @game.finished? || @game.needs_retry?
      return respond_with_game
    end

    content = message_params[:content].to_s.strip
    if content.blank?
      return respond_with_game
    end

    user_message = persist_user_message!(content)

    if @game.win_confirmation?(content)
      @game.mark_won!
      @user_message = user_message
      load_game
      return respond_after_turn
    end

    if @game.question_count >= Game::MAX_QUESTIONS
      @game.mark_lost!
      @user_message = user_message
      load_game
      return respond_after_turn
    end

    ask_bot!(user_content: content, persist_user_message: false, user_message: user_message)
  end

  def retry
    load_game
    pending = @game.pending_retry.presence || (@game.awaiting_reply? ? @game.last_message.content : nil)

    if pending.blank? || @game.finished?
      return respond_with_game
    end

    ask_bot!(user_content: pending, persist_user_message: false, user_message: @game.last_message)
  end

  def destroy_all
    load_game
    Message.transaction do
      Message.where(session_id: session_id).find_each(&:destroy!)
    end
    @game.reset!
    redirect_to messages_url
  end

  private

  def ask_bot!(user_content:, persist_user_message:, user_message: nil)
    user_message ||= persist_user_message!(user_content) if persist_user_message
    @user_message = user_message
    @game.pending_retry = user_content

    prompt = GamePrompt.build(
      question_number: @game.next_question_number,
      asked_questions: @game.asked_questions
    )
    chat_history = [{ role: "system", content: prompt }]
    @game.messages.each do |message|
      chat_history << { role: message.role, content: message.content }
    end
    if user_message.blank?
      chat_history << { role: "user", content: user_content }
    end

    reply = ChatService.new(initial_prompt: prompt).call(chat_history: chat_history)
    @ai_message = Message.create!(role: "assistant", session_id: session_id, content: reply)
    @game.pending_retry = nil
    load_game
    respond_after_turn
  rescue ChatService::Error => error
    Rails.logger.error("Chat request failed: #{error.class}: #{error.message}")
    load_game
    @retry_content = user_content
    respond_to do |format|
      format.turbo_stream { render :error }
      format.html { redirect_to messages_url, alert: "Sorry, I couldn't get a reply just now. Please try again." }
    end
  end

  def persist_user_message!(content)
    Message.create!(role: "user", session_id: session_id, content: content)
  end

  def respond_after_turn
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to messages_url }
    end
  end

  def respond_with_game
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace("game-screen", partial: "messages/game_screen") }
      format.html { redirect_to messages_url }
    end
  end

  def load_game
    @game = Game.new(session_id: session_id, rails_session: session)
    @messages = @game.messages
  end

  def session_id
    session[:game_session_id] ||= request.session.id.to_s.presence || SecureRandom.uuid
  end

  def check_authenticated
    return if current_user.present?

    if request.format.html? || request.format.turbo_stream?
      redirect_to root_path, alert: "Please log in to play."
    else
      render plain: "401 Unauthorized", status: :unauthorized
    end
  end

  def message_params
    params.require(:message).permit(:content)
  end
end
