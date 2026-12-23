-- | Options for starting a Tox instance.
module Network.Tox.C.Options
    ( Options (..)
    , defaultOptions
    , withOptions
    , peekOptions
    ) where

import           Control.Monad         (void)
import           Data.ByteString       (ByteString)
import           Data.Coerce           (coerce)
import qualified FFI.Tox.Options       as Raw
import           FFI.Tox.Types         (OptionsPtr)
import           Foreign.C.ConstPtr    (unConstPtr)
import           Foreign.C.Enum        (fromCEnum, toCEnum)
import           Foreign.C.String      (withCString)
import           Foreign.Marshal.Utils (fromBool, toBool)
import           Network.Tox.C.Marshal (peekNullableString, peekSizedBytes,
                                        withBytesLen, withNew)
import           Network.Tox.C.Types   (ErrOptionsNew, OptionsProxyType,
                                        OptionsSavedataType, Port (..))

-- | Options for a new Tox instance.
data Options = Options
    { ipv6Enabled                   :: Bool
    , udpEnabled                    :: Bool
    , localDiscoveryEnabled         :: Bool
    , dhtAnnouncementsEnabled       :: Bool
    , proxyType                     :: OptionsProxyType
    , proxyHost                     :: String
    , proxyPort                     :: Port
    , startPort                     :: Port
    , endPort                       :: Port
    , tcpPort                       :: Port
    , holePunchingEnabled           :: Bool
    , savedataType                  :: OptionsSavedataType
    , savedata                      :: ByteString
    , experimentalGroupsPersistence :: Bool
    , experimentalDisableDns        :: Bool
    }
    deriving (Eq, Read, Show)

-- | Default options returned by C for a new instance.
defaultOptions :: IO (Either ErrOptionsNew Options)
defaultOptions = withNew Raw.tox_options_new Raw.tox_options_free peekOptions

-- | Run an action with C options set to these values.
withOptions :: Options -> (OptionsPtr -> IO a) -> IO (Either ErrOptionsNew a)
withOptions options action =
    withNew Raw.tox_options_new Raw.tox_options_free $ \ptr ->
    withCString (proxyHost options) $ \proxyHostPtr ->
    withBytesLen (savedata options) $ \savedataPtr savedataLen -> do
        Raw.tox_options_set_experimental_owned_data ptr (fromBool False)
        Raw.tox_options_set_experimental_thread_safety ptr (fromBool True)
        Raw.tox_options_set_ipv6_enabled ptr (fromBool (ipv6Enabled options))
        Raw.tox_options_set_udp_enabled ptr (fromBool (udpEnabled options))
        Raw.tox_options_set_local_discovery_enabled ptr
            (fromBool (localDiscoveryEnabled options))
        Raw.tox_options_set_dht_announcements_enabled ptr
            (fromBool (dhtAnnouncementsEnabled options))
        Raw.tox_options_set_proxy_type ptr (toCEnum (proxyType options))
        void $ Raw.tox_options_set_proxy_host ptr proxyHostPtr
        Raw.tox_options_set_proxy_port ptr (coerce (proxyPort options))
        Raw.tox_options_set_start_port ptr (coerce (startPort options))
        Raw.tox_options_set_end_port ptr (coerce (endPort options))
        Raw.tox_options_set_tcp_port ptr (coerce (tcpPort options))
        Raw.tox_options_set_hole_punching_enabled ptr
            (fromBool (holePunchingEnabled options))
        Raw.tox_options_set_savedata_type ptr (toCEnum (savedataType options))
        void $ Raw.tox_options_set_savedata_data ptr savedataPtr savedataLen
        Raw.tox_options_set_experimental_groups_persistence ptr
            (fromBool (experimentalGroupsPersistence options))
        Raw.tox_options_set_experimental_disable_dns ptr
            (fromBool (experimentalDisableDns options))
        action ptr

-- | Read the values of a C options object.
peekOptions :: OptionsPtr -> IO Options
peekOptions ptr =
    Options
        <$> (toBool <$> Raw.tox_options_get_ipv6_enabled ptr)
        <*> (toBool <$> Raw.tox_options_get_udp_enabled ptr)
        <*> (toBool <$> Raw.tox_options_get_local_discovery_enabled ptr)
        <*> (toBool <$> Raw.tox_options_get_dht_announcements_enabled ptr)
        <*> (fromCEnum <$> Raw.tox_options_get_proxy_type ptr)
        <*> (unConstPtr <$> Raw.tox_options_get_proxy_host ptr
                >>= peekNullableString)
        <*> (Port <$> Raw.tox_options_get_proxy_port ptr)
        <*> (Port <$> Raw.tox_options_get_start_port ptr)
        <*> (Port <$> Raw.tox_options_get_end_port ptr)
        <*> (Port <$> Raw.tox_options_get_tcp_port ptr)
        <*> (toBool <$> Raw.tox_options_get_hole_punching_enabled ptr)
        <*> (fromCEnum <$> Raw.tox_options_get_savedata_type ptr)
        <*> peekSizedBytes
                (unConstPtr <$> Raw.tox_options_get_savedata_data ptr)
                (Raw.tox_options_get_savedata_length ptr)
        <*> (toBool <$> Raw.tox_options_get_experimental_groups_persistence ptr)
        <*> (toBool <$> Raw.tox_options_get_experimental_disable_dns ptr)
