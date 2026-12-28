require "test_helper"

class GameTest < ActiveSupport::TestCase
  setup do
    @session = {}
    @game = Game.new(session_id: "game-test", rails_session: @session)
  end

  test "starts idle with no questions" do
    assert @game.idle?
    assert_equal 0, @game.question_count
    assert_equal 1, @game.next_question_number
  end

  test "counts assistant questions from saved messages" do
    Message.create!(session_id: "game-test", role: "assistant", content: "Is it alive?")
    Message.create!(session_id: "game-test", role: "user", content: "Yes")
    Message.create!(session_id: "game-test", role: "assistant", content: "Is it a mammal?")

    assert @game.playing?
    assert_equal 2, @game.question_count
    assert_equal 3, @game.next_question_number
    assert_equal ["Is it alive?", "Is it a mammal?"], @game.asked_questions
  end

  test "yes variants never confirm a win regardless of the question wording" do
    question = Message.create!(session_id: "game-test", role: "assistant", content: "Is it a living thing?")

    [
      "Is it a living thing?", "Is it a bicycle?", "Is it an animal?", "Is it the sun?",
      "Are you thinking of a bicycle?", "My guess is a bicycle.",
      "I'm guessing a bicycle.", "I am guessing a bicycle.", "Is it bigger than a breadbox?"
    ].each do |content|
      question.update!(content: content)

      ["Yes", "y", "yeah", "yep", " YES! ", "Yeah.", "YEP?"].each do |answer|
        assert_not @game.win_confirmation?(answer), "#{answer.inspect} must not win after #{content.inspect}"
      end
      assert @game.playing?
      assert_equal 1, @game.question_count
    end
  end

  test "explicit win confirmations do not depend on question wording" do
    question = Message.create!(session_id: "game-test", role: "assistant", content: "Is it alive?")

    ["Is it alive?", "Is it a living thing?", "Is it a bicycle?"].each do |content|
      question.update!(content: content)

      [
        "You got it!", "Correct", "That's it", "Thats it", "That's right", "Thats right",
        "Yes you got it", "  YOU GOT IT!!!  "
      ].each do |answer|
        assert @game.win_confirmation?(answer), "#{answer.inspect} must win after #{content.inspect}"
      end
    end
  end

  test "wrong guesses and negative answers do not confirm a win" do
    Message.create!(session_id: "game-test", role: "assistant", content: "Is it a bicycle?")

    ["Wrong guess", "Wrong", "Nope", "No"].each do |answer|
      assert_not @game.win_confirmation?(answer)
    end
    assert @game.playing?
  end

  test "tracks won and lost states in the session" do
    Message.create!(session_id: "game-test", role: "assistant", content: "Is it a bicycle?")
    @game.mark_won!
    assert @game.won?
    assert @game.finished?

    @game.reset!
    assert @game.idle? || @game.playing?
    @game.mark_lost!
    assert @game.lost?
  end
end
