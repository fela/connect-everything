# Run from the repository root: ruby test/session_cookie_test.rb
ENV['APP_ENV'] = 'test'
require 'minitest/autorun'
require 'rack/mock'
require 'base64'
require 'json'
require './app'

class SessionCookieTest < Minitest::Test
  def app
    Rack::MockRequest.new(Sinatra::Application)
  end

  def cookie_for(json)
    "rack.session=#{Rack::Utils.escape(Base64.strict_encode64(json))}"
  end

  def assert_fresh_session(response, json)
    assert_equal 200, response.status, "cookie #{json}"
    name_input = response.body[/<input id='nameinput'[^>]*>/]
    refute_includes name_input, 'value=', "cookie #{json}: kept name"
    assert response.body.include?("id='instructions'"), "cookie #{json}: no instructions"
  end

  def test_cookie_with_unexpected_json_shape_starts_a_fresh_session
    id = '"session_id":"' + 'a' * 64 + '"'
    [
      '[1]', '1', 'true', '"x"', 'null', '{"session_id":1}', '{"session_id":null}',
      "{#{id},\"name\":true}", "{#{id},\"name\":1.5}", "{#{id},\"name\":[\"Alice\"]}",
      "{#{id},\"name\":\"\xFF\"}", "{#{id},\"already_played\":\"yes\"}",
      "{#{id},\"name\":\"Alice\",\"other\":1}",
    ].each do |json|
      assert_fresh_session(app.get('/', 'HTTP_COOKIE' => cookie_for(json)), json)
    end
  end

  def test_valid_cookie_keeps_the_players_session
    json = JSON.dump('session_id' => 'a' * 64, 'name' => 'Alice', 'already_played' => true)
    response = app.get('/', 'HTTP_COOKIE' => cookie_for(json))
    assert_equal 200, response.status
    assert response.body.include?("value='Alice'")
    refute response.body.include?("id='instructions'")
  end

  def test_saving_a_score_over_a_rejected_cookie_writes_a_readable_session
    DB.transaction(rollback: :always) do
      json = "{\"session_id\":\"#{'a' * 64}\",\"note\":\"\xFF\"}"
      response = app.post('/submitscore', 'HTTP_COOKIE' => cookie_for(json),
                          input: 'name=Bob&level=1&score=20')
      assert_equal 303, response.status
      cookie = response['Set-Cookie'][/rack\.session=[^;]+/]
      response = app.get('/', 'HTTP_COOKIE' => cookie)
      assert response.body.include?("value='Bob'")
      refute response.body.include?("id='instructions'")
    end
  end
end
