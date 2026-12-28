require "test_helper"

class GamePromptTest < ActiveSupport::TestCase
  test "includes the current question number and previously asked questions" do
    prompt = GamePrompt.build(
      question_number: 4,
      asked_questions: ["Is it alive?", "Is it a mammal?", "Does it live in water?"]
    )

    assert_includes prompt, "question 4 of 20"
    assert_includes prompt, "Ask exactly one short yes/no question"
    assert_includes prompt, "Do not repeat any question already asked"
    assert_includes prompt, "must make a concrete guess on question 20"
    assert_includes prompt, "- Is it alive?"
    assert_includes prompt, "- Does it live in water?"
  end

  test "says none yet when no questions have been asked" do
    prompt = GamePrompt.build(question_number: 1, asked_questions: [])

    assert_includes prompt, "question 1 of 20"
    assert_includes prompt, "- none yet"
  end
end
