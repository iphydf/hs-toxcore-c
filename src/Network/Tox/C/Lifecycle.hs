-- | Creating and destroying Tox and ToxAv instances.
module Network.Tox.C.Lifecycle
    ( withTox
    , withToxLogging
    , LogCallback
    , withLoggedOptions
    , withToxAv
    ) where

import           Control.Exception     (bracket, finally)
import           Data.Word             (Word32)
import qualified FFI.Tox.Av            as Raw
import qualified FFI.Tox.Events        as Raw
import qualified FFI.Tox.Options       as Raw
import qualified FFI.Tox.Tox           as Raw
import qualified FFI.Tox.Types         as Raw
import           Foreign.C.Enum        (fromCEnum)
import           Foreign.Ptr           (freeHaskellFunPtr)
import           Network.Tox.C.Marshal (freeCallbacks, newCallbackRegistry,
                                        peekNullableString, withNew)
import           Network.Tox.C.Options (Options, withOptions)
import           Network.Tox.C.Types   (AvErrNew, ErrNew (..),
                                        ErrOptionsNew (..), LogLevel, Tox (..),
                                        ToxAv (..))

-- | Create a Tox instance with these options for an action and destroy it
-- afterwards. Poll events with 'Network.Tox.C.Events.toxEventsIterate'.
withTox :: Options -> (Tox -> IO a) -> IO (Either ErrNew a)
withTox options action = withFlatOptions options (withNewTox action)

-- | Callback for Tox log entries: level, source file, line, function and
-- message. This runs on the iterating thread and must not throw.
type LogCallback = LogLevel -> String -> Word32 -> String -> String -> IO ()

-- | 'withTox', with Tox's log messages going to the callback.
withToxLogging :: Options -> LogCallback -> (Tox -> IO a) -> IO (Either ErrNew a)
withToxLogging options callback action = withLoggedOptions options callback (withNewTox action)

withNewTox :: (Tox -> IO a) -> Raw.OptionsPtr -> IO (Either ErrNew a)
withNewTox action optionsPtr =
    withNew (Raw.tox_new optionsPtr) Raw.tox_kill $ \tox -> do
        Raw.tox_events_init tox
        action (Tox tox)

-- | Run an action with C options that have this log callback.
withLoggedOptions :: Options -> LogCallback -> (Raw.OptionsPtr -> IO (Either ErrNew a)) -> IO (Either ErrNew a)
withLoggedOptions options callback action =
    bracket (Raw.wrapOptionsLogCb (logCb callback)) freeHaskellFunPtr $ \logger ->
        withFlatOptions options $ \optionsPtr -> do
            Raw.tox_options_set_log_callback optionsPtr logger
            action optionsPtr

withFlatOptions :: Options -> (Raw.OptionsPtr -> IO (Either ErrNew a)) -> IO (Either ErrNew a)
withFlatOptions options action = flatten <$> withOptions options action
  where
    flatten (Left ErrOptionsNewMalloc) = Left ErrNewMalloc
    flatten (Right result)             = result

logCb :: LogCallback -> Raw.OptionsLogCb
logCb callback _ level file line function message _ = do
    file' <- peekNullableString file
    function' <- peekNullableString function
    message' <- peekNullableString message
    callback (fromCEnum level) file' line function' message'

-- | Create a ToxAv instance on this Tox instance for an action. Destroy the
-- instance and free registered callbacks afterwards.
withToxAv :: Tox -> (ToxAv -> IO a) -> IO (Either AvErrNew a)
withToxAv (Tox tox) action = do
    callbacks <- newCallbackRegistry
    withNew (Raw.toxav_new tox) Raw.toxav_kill (\av -> action (ToxAv av callbacks))
        `finally` freeCallbacks callbacks
