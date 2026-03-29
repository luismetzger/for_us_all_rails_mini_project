require "rails_helper"

RSpec.describe "Authentication", type: :request do
  let(:department) { create(:department) }
  let(:user) { create(:user, department: department, password: "password123") }

  describe "GET /users/sign_in" do
    it "returns 200 with login form" do
      get new_user_session_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sign in")
    end

    it "redirects authenticated users to root" do
      sign_in user
      get new_user_session_path
      expect(response).to redirect_to(root_path)
    end
  end

  describe "POST /users/sign_in" do
    it "signs in with valid credentials and redirects to root" do
      post user_session_path, params: { user: { email: user.email, password: "password123" } }
      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include("Dashboard")
    end

    it "re-renders login with wrong password" do
      post user_session_path, params: { user: { email: user.email, password: "wrong" } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Invalid email or password")
    end

    it "re-renders login with non-existent email" do
      post user_session_path, params: { user: { email: "nobody@example.com", password: "password123" } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Invalid email or password")
    end
  end

  describe "DELETE /users/sign_out" do
    it "signs out and redirects" do
      sign_in user
      delete destroy_user_session_path
      expect(response).to have_http_status(:redirect)
    end
  end

  describe "GET /users/sign_up" do
    it "returns 200 with registration form" do
      get new_user_registration_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sign up")
    end
  end

  describe "POST /users (registration)" do
    let(:valid_params) do
      {
        user: {
          first_name: "Test",
          last_name: "User",
          email: "newuser@example.com",
          password: "password123",
          password_confirmation: "password123",
          department_id: department.id
        }
      }
    end

    it "registers a new user and redirects to root" do
      expect { post user_registration_path, params: valid_params }.to change(User, :count).by(1)
      expect(response).to redirect_to(root_path)
    end

    it "re-renders form with missing first_name" do
      post user_registration_path, params: { user: valid_params[:user].merge(first_name: "") }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("First name")
    end

    it "re-renders form with invalid email" do
      post user_registration_path, params: { user: valid_params[:user].merge(email: "bad") }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Email")
    end

    it "re-renders form with mismatched passwords" do
      post user_registration_path, params: { user: valid_params[:user].merge(password_confirmation: "nope") }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "unauthenticated access" do
    it "redirects protected pages to login" do
      get root_path
      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
