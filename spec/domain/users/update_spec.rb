require "rails_helper"

RSpec.describe Users::Update do
  let!(:user) { create(:user, email: "natas@example.com", nickname: "natas", password: "top-secret-password") }

  let!(:current_session) { create(:session, user: user) }

  def update(id: user.id, current_password: "top-secret-password", **attributes)
    described_class.for(
      user: user,
      current_session: current_session,
      current_password: current_password,
      id: id,
      attributes: attributes
    )
  end

  def saved_values(user)
    user.reload.attributes.except("updated_at")
  end

  it "changes only the given fields" do
    expect { update(nickname: "natas_new") }
      .to change { saved_values(user) }
      .to(saved_values(user).merge("nickname" => "natas_new"))
  end

  it "returns the updated user" do
    expect(update(nickname: "natas_new")).to eq(user).and have_attributes(nickname: "natas_new")
  end

  it "changes the password" do
    update(password: "a-brand-new-password")
    expect(User.authenticate_by(email: "natas@example.com", password: "a-brand-new-password")).to eq(user)
  end

  it "saves a password given as a number as text" do
    update(password: 123_456_789_012)
    expect(User.authenticate_by(email: "natas@example.com", password: "123456789012")).to eq(user)
  end

  it "also works when the id comes as text, like from a URL" do
    update(id: user.id.to_s, nickname: "natas_new")
    expect(user.reload.nickname).to eq("natas_new")
  end

  it "changes nothing when no fields are given" do
    expect { update }.not_to change { saved_values(user) }
  end

  it "raises a validation error and saves nothing when a value is invalid" do
    expect { update(nickname: "natas_new", password: "short") }.to raise_error(ActiveRecord::RecordInvalid)
    expect(saved_values(user)).to include("nickname" => "natas")
  end

  it "changes the nickname without the current password" do
    update(current_password: nil, nickname: "natas_new")
    expect(user.reload.nickname).to eq("natas_new")
  end

  it "raises IncorrectCurrentPassword and changes nothing when the current password is wrong" do
    expect { update(current_password: "wrong-password", email: "new@example.com") }
      .to raise_error(Users::Errors::IncorrectCurrentPassword)
    expect(user.reload.email).to eq("natas@example.com")
  end

  it "raises IncorrectCurrentPassword and changes nothing when the current password is missing" do
    expect { update(current_password: nil, password: "a-brand-new-password") }
      .to raise_error(Users::Errors::IncorrectCurrentPassword)
    expect(user.reload.authenticate("top-secret-password")).to eq(user)
  end

  it "logs out other devices when the password changes, but keeps this one" do
    create(:session, user: user)
    create(:session)
    update(password: "a-brand-new-password")
    expect(user.sessions).to contain_exactly(current_session)
    expect(Session.count).to eq(2)
  end

  it "keeps other devices logged in when the password does not change" do
    create(:session, user: user)
    expect { update(email: "new@example.com", nickname: "natas_new") }.not_to change(Session, :count)
  end

  it "raises AccessDenied and changes no one for someone else's id" do
    other_user = create(:user, nickname: "other")
    expect { update(id: other_user.id, nickname: "hacked") }.to raise_error(Users::Errors::AccessDenied)
    expect([ user.reload.nickname, other_user.reload.nickname ]).to eq(%w[natas other])
  end

  it "raises AccessDenied for an id that does not exist" do
    expect { update(id: 999_999_999, nickname: "hacked") }.to raise_error(Users::Errors::AccessDenied)
  end
end
