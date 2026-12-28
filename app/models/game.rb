class Game
  MAX_QUESTIONS = 20
  START_SIGNAL = "I'm ready, start!"
  WIN_PHRASES = [
    "you got it",
    "correct",
    "that's it",
    "thats it",
    "that's right",
    "thats right",
    "yes you got it"
  ].freeze
  WRONG_GUESS_PHRASES = [
    "wrong guess",
    "wrong",
    "nope"
  ].freeze

  attr_reader :session_id, :rails_session

  def initialize(session_id:, rails_session:)
    @session_id = session_id
    @rails_session = rails_session
  end

  def messages
    Message.where(session_id: session_id).order(:created_at, :id)
  end

  def assistant_messages
    messages.where(role: "assistant")
  end

  def question_count
    [assistant_messages.count, MAX_QUESTIONS].min
  end

  def next_question_number
    [question_count + 1, MAX_QUESTIONS].min
  end

  def asked_questions
    assistant_messages.pluck(:content)
  end

  def last_message
    messages.last
  end

  def last_assistant_message
    assistant_messages.last
  end

  def started?
    assistant_messages.exists?
  end

  def awaiting_reply?
    last_message&.role == "user"
  end

  def status
    stored = rails_session[:game_status].to_s
    return stored if %w[won lost].include?(stored)
    return "idle" unless started?

    "playing"
  end

  def playing?
    status == "playing"
  end

  def idle?
    status == "idle"
  end

  def finished?
    won? || lost?
  end

  def won?
    status == "won"
  end

  def lost?
    status == "lost"
  end

  def guess_pending?
    playing? && last_assistant_message.present? && guess?(last_assistant_message.content)
  end

  def win_confirmation?(content)
    normalized = normalize(content)
    return true if WIN_PHRASES.include?(normalized)

    guess_pending? && %w[yes y yeah yep].include?(normalized)
  end

  def wrong_guess?(content)
    WRONG_GUESS_PHRASES.include?(normalize(content))
  end

  def mark_won!
    rails_session[:game_status] = "won"
  end

  def mark_lost!
    rails_session[:game_status] = "lost"
  end

  def reset!
    rails_session[:game_status] = "idle"
    rails_session[:pending_retry] = nil
    rails_session.delete(:chat_session)
    rails_session.delete(:chat_history)
    rails_session.delete(:num_questions)
  end

  def pending_retry
    rails_session[:pending_retry]
  end

  def pending_retry=(content)
    rails_session[:pending_retry] = content
  end

  def needs_retry?
    pending_retry.present? || awaiting_reply?
  end

  def guess?(content)
    text = content.to_s.strip
    text.match?(/\Ais it (a|an|the)\b/i) ||
      text.match?(/\Aare you thinking of\b/i) ||
      text.match?(/\Amy guess is\b/i) ||
      text.match?(/\Ai(?:'m| am) guessing\b/i)
  end

  private

  def normalize(content)
    content.to_s.strip.downcase.gsub(/[.!?]+$/, "")
  end
end
