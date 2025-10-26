class GameChannel < ApplicationCable::Channel
  def subscribed
    game = Game.find_by(id: params[:game_id])
    if game.present?
      stream_for game
    else
      reject
    end
  end
end
