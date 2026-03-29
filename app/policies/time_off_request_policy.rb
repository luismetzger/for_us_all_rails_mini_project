class TimeOffRequestPolicy
  attr_reader :user, :record

  def initialize(user, record)
    @user = user
    @record = record
  end

  def index?
    true
  end

  def show?
    owner? || manager_of_owner? || user.admin?
  end

  def create?
    true
  end

  def update?
    owner? && record.pending?
  end

  def destroy?
    owner? && record.pending?
  end

  def approve?
    (user.manager? && user.manages?(record.user)) || user.admin?
  end

  def deny?
    approve?
  end

  class Scope
    attr_reader :user, :scope

    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      if user.admin?
        scope.all
      elsif user.manager?
        scope.where(user_id: [ user.id ] + user.direct_reports.pluck(:id))
      else
        scope.where(user_id: user.id)
      end
    end
  end

  private

  def owner?
    record.user_id == user.id
  end

  def manager_of_owner?
    user.manager? && user.manages?(record.user)
  end
end
