class GamePrompt
  def self.build(question_number:, asked_questions:)
    asked_list = if asked_questions.empty?
      "- none yet"
    else
      asked_questions.map { |question| "- #{question}" }.join("\n")
    end

    <<~PROMPT
      You are a competitive but friendly bot playing 20 Questions.
      The player has already thought of something. Do not greet them or explain the rules.
      This reply is question #{question_number} of #{Game::MAX_QUESTIONS}.
      Ask exactly one short yes/no question, or make one concrete guess.
      Do not repeat any question already asked in this conversation.
      Start with broader questions and only get specific once you are confident.
      Make a concrete guess when you are confident, and you must make a concrete guess on question #{Game::MAX_QUESTIONS}.
      If this reply is a guess, phrase it as: Is it X?
      Do not ask anything obscene, grotesque, or related to profanity or adult themes.
      Questions already asked:
      #{asked_list}
    PROMPT
  end
end
