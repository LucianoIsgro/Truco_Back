class PlayerCardsController < ApplicationController
    before_action :set_player_card, only: [:show,:destroy]
    before_action :set_game, only:[:create,:dropped_by_game]
    before_action :set_player, only: [:create,:drop_player_card,:get_player_cards,:dropped,:reset,:dropped_by_game]
    before_action :set_card, only: [:drop_player_card]

    def set_game
        @game=Game.find_by(id: params[:game_id])
        return if @game.present?
        respond_to do |format|
            format.json { render status: 400, json: :no_exist }
        end
    end

    def set_player
        @player = Player.find_by(id: session[:current_player_id])
        return if @player.present?
        respond_to do |format|
            format.json {render status: 400, json: :no_exist}
        end
    end

    def set_card
        @card = Card.find_by(id: params[:card_id])
        return if @card.present?
        respond_to do |format|
            format.json {render status: 400 , json: :no_exist}
        end
    end


    def delete_player_card
        @player_card = PlayerCard.find_by(card_id: params[:card_id])
       
        respond_to do |format|
            if @player_card.destroy
            format.json {render status: 200, json: {message: "Se eliminó"} }
            else
            format.json { render status: 400, json: {message: @player_card.errors.full_messages}}   
            end
        end       
    end
   
    def get_player_cards
        
        player_cards=PlayerCard.where(player_id: @player.id,dropped: false )
        cards = []
        player_cards.each do |card|
            cards.push(Card.find_by(id: card.card_id))
        end
        respond_to do |format|
            format.json {render status: 200, json: cards }
        end
    end
    
    def dropped
        dropped_player_cards=PlayerCard.where(player_id: @player.id,dropped: true )
        ordered=dropped_player_cards.order(:order)
        dropped_cards = []
        ordered.each do |card|
            dropped_cards.push(Card.find_by(id: card.card_id))
        end
        respond_to do |format|
            format.json {render status: 200, json: dropped_cards }
        end
    end



    def drop_player_card
        #@player_card = PlayerCard.find(params[:card_id,:player_id])
        @player_card = PlayerCard.where(card_id: @card.id, player_id: @player.id)

        respond_to do |format|
            if @player_card.update(player_card_params)
                broadcast_board_update(current_game)
                format.json {render status: 200, json: @player_card}
            else
              format.json {render status: 400, json: {message: @player_card.errors.full_messages}}
            end
        end
    end


    def index
        respond_to do |format|
            format.json {render status: 200, json: PlayerCard.all }
        end
    end
    
    def show
        respond_to do |format|
            format.json {render status:200, json: @player_card}
        end
    end


    def create
        @deck=@game.cards.shuffle
        @player_card = PlayerCard.new()
        @player_card.order = 0
        @player_card.card = @deck[0]
        @deck.delete_at(0)
        @player_card.player = @player
       
        respond_to do |format|
            if (@player.cards.length < 3)
              if @player_card.save
                  format.json {render status: 200, json: @player_card.card }
              else
                  format.json {render status: 400, json: {message: @player_card.errors.full_messages}}
              end
            else
                format.json {render status: 400, json: {message: "Ya tiene cartas"}}
            end
        end
    end

    def destroy
        respond_to do |format|
            if @player_card.destroy
                format.json { render status: 200, json: @player_card}
            else
                format.json { render status: 400, json: {message: @player_card.errors.full_messages}}
            end
        end
    end

    def reset
        PlayerCard.where(player_id: @player.id).destroy_all
        broadcast_board_update(current_game)

        respond_to do |format|
            format.json { render status: 200, json: {message: "Cartas reiniciadas"} }
        end
    end

    def dropped_by_game
        dropped_by_player = board_state_payload(@game)

        respond_to do |format|
            format.json { render status: 200, json: dropped_by_player }
        end
    end

    private
    def set_player_card
        @player_card = PlayerCard.find_by(id: params[:id])
       
        return if @player_card.present?
        
        respond_to do |format|
            format.json { render status: 400, json: :no_exist }
        end

    end

    def player_card_params
        params.permit(:dropped,:order);
    end

    def current_game
        return @game if defined?(@game) && @game.present?
        return @current_game if defined?(@current_game)
        @current_game = @player&.player_games&.order(created_at: :desc)&.first&.game
    end

    def board_state_payload(game)
        return {} unless game.present?

        game.players.each_with_object({}) do |player, acc|
            player_cards = PlayerCard.where(player_id: player.id, dropped: true).order(:order)
            acc[player.id] = player_cards.map { |pc| Card.find_by(id: pc.card_id) }.compact
        end
    end

    def broadcast_board_update(game)
        return unless game.present?

        GameChannel.broadcast_to(
            game,
            {
                type: 'board_update',
                dropped_cards: board_state_payload(game)
            }
        )
    end

end
