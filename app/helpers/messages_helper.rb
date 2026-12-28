module MessagesHelper
  STANDARD_REPLIES = ["Yes", "No", "Sometimes", "Don't know"].freeze
  GUESS_REPLIES = ["You got it!", "Wrong guess"].freeze

  def question_progress_label(game)
    if game.idle?
      "Question 0 / 20"
    else
      "Question #{game.question_count} / 20"
    end
  end
end
