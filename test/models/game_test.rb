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

  test "detects a guess and a win confirmation" do
    Message.create!(session_id: "game-test", role: "assistant", content: "Is it a bicycle?")

    assert @game.guess_pending?
    assert @game.win_confirmation?("You got it!")
    assert @game.win_confirmation?("yes")
    assert_not @game.win_confirmation?("no")
  end

  test "does not treat a normal yes/no question as a guess" do
    Message.create!(session_id: "game-test", role: "assistant", content: "Is it bigger than a breadbox?")

    assert_not @game.guess_pending?
    assert_not @game.win_confirmation?("yes")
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
