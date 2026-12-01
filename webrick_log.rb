require 'webrick'

# A client, often Render's proxy, may drop a kept-alive connection. WEBrick
# logs that as ERROR with a backtrace, which Render then flags as an error.
module ConnectionResetAsInfo
  def error(msg)
    if msg.is_a?(Errno::ECONNRESET)
      return info("Client closed the connection: #{msg.message}")
    end
    super
  end
end

WEBrick::BasicLog.prepend(ConnectionResetAsInfo)
