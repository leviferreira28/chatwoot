class Api::V1::Accounts::InternalChat::RoomsController < Api::V1::Accounts::InternalChat::BaseController
  ROOM_TYPES = %w[direct group].freeze

  before_action :fetch_room, only: [:show, :update, :read, :typing]
  before_action :validate_room_type, only: [:create]

  def index
    join_general_room
    rooms = InternalChat::Room.where(account: Current.account)
                              .visible_to(Current.user)
                              .includes(members: :user)
                              .order(InternalChat::Room.arel_table[:last_message_at].desc.nulls_last)
    render json: { payload: serializer.serialize_many(rooms) }
  end

  def show
    render json: serializer.serialize(@room)
  end

  def create
    room = if params.require(:room_type) == 'direct'
             builder.direct_with(Current.account.users.find(params.require(:user_id)))
           else
             builder.group(name: params.require(:name), user_ids: account_user_ids(params[:user_ids]))
           end
    render json: serializer.serialize(room)
  end

  # Groups only: rename and add or remove members. Any member can manage the group.
  def update
    return head :unprocessable_entity unless @room.group?

    InternalChat::Room.transaction do
      @room.update!(name: params[:name]) if params[:name].present?
      account_user_ids(params[:add_user_ids]).each { |user_id| @room.members.find_or_create_by!(user_id: user_id) }
      @room.members.where(user_id: Array(params[:remove_user_ids])).delete_all
    end
    InternalChat::Broadcaster.new(room: @room).room_updated
    render json: serializer.serialize(@room.reload)
  end

  def read
    member = @room.members.find_or_create_by!(user_id: Current.user.id)
    member.update!(last_read_at: Time.current)
    InternalChat::Broadcaster.new(room: @room).room_read(member) unless @room.general?
    head :ok
  end

  def typing
    InternalChat::Broadcaster.new(room: @room).typing(Current.user, ActiveModel::Type::Boolean.new.cast(params[:typing]))
    head :ok
  end

  private

  def validate_room_type
    return if ROOM_TYPES.include?(params[:room_type])

    render json: { error: I18n.t('internal_chat.errors.invalid_room_type') }, status: :unprocessable_entity
  end

  def join_general_room
    general = InternalChat::Room.general_for(Current.account)
    general.members.find_or_create_by!(user_id: Current.user.id) { |member| member.last_read_at = Time.current }
  end

  def serializer
    InternalChat::RoomSerializer.new(viewer: Current.user, account: Current.account)
  end

  def builder
    InternalChat::RoomBuilder.new(account: Current.account, user: Current.user)
  end
end
