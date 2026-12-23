-- | Running a Tox instance without sockets or a clock.
module Network.Tox.C.Machine
    ( Machine
    , MachineCallbacks (..)
    , withToxMachine
    , toxMachineSetTime
    , toxMachineReceive
    , toxMachineAccept
    , toxMachineRead
    , toxMachineClosed
    ) where

import           Control.Exception         (bracket)
import           Control.Monad             (void)
import           Data.ByteString           (ByteString)
import qualified Data.ByteString           as BS
import qualified Data.ByteString.Unsafe    as BS
import           Data.Word                 (Word32, Word64)
import qualified FFI.Tox.Events            as Raw
import qualified FFI.Tox.Machine           as Raw
import qualified FFI.Tox.Types             as Raw
import           Foreign.Marshal.Utils     (copyBytes)
import           Foreign.Ptr               (castPtr, freeHaskellFunPtr, nullPtr)
import           Network.Tox.C.Lifecycle   (LogCallback, withLoggedOptions)
import           Network.Tox.C.Marshal     (peekFixedBytes, withBytesLen,
                                            withFixedBytes, withNew)
import           Network.Tox.C.Options     (Options)
import           Network.Tox.C.Types       (ErrNew, MachineIp, Port (..),
                                            Tox (..))

newtype Machine = Machine Raw.MachinePtr

-- | Callbacks for the network. These run on the thread that called C and must
-- not call the machine or the Tox instance.
data MachineCallbacks = MachineCallbacks
    { machineRandom :: Int -> IO ByteString
      -- ^ Return this many random bytes.
    , machineSend   :: MachineIp -> Port -> ByteString -> IO ()
    , machineOpen   :: Word32 -> MachineIp -> Port -> IO ()
    , machineWrite  :: Word32 -> ByteString -> IO ()
    , machineClose  :: Word32 -> IO ()
    }

-- | 'Network.Tox.C.Lifecycle.withToxLogging' for a machine that starts at this
-- time in milliseconds.
withToxMachine :: MachineCallbacks -> Word64 -> Options -> LogCallback -> (Machine -> Tox -> IO a) -> IO (Either ErrNew a)
withToxMachine callbacks now options logger action =
    withLoggedOptions options logger $ \optionsPtr ->
    wrapped (Raw.wrapMachineRandomCb random) $ \randomCb ->
    wrapped (Raw.wrapMachineSendCb send) $ \sendCb ->
    wrapped (Raw.wrapMachineOpenCb open) $ \openCb ->
    wrapped (Raw.wrapMachineWriteCb write) $ \writeCb ->
    wrapped (Raw.wrapMachineCloseCb close) $ \closeCb ->
    withNew (Raw.tox_machine_new optionsPtr now randomCb sendCb openCb writeCb closeCb nullPtr) Raw.tox_machine_kill $ \machine -> do
        tox <- Raw.tox_machine_get_tox machine
        Raw.tox_events_init tox
        action (Machine machine) (Tox tox)
  where
    wrapped wrap = bracket wrap freeHaskellFunPtr
    random ptr size _ = do
        bytes <- machineRandom callbacks (fromIntegral size)
        BS.unsafeUseAsCStringLen bytes $ \(from, len) -> copyBytes ptr (castPtr from) (min len (fromIntegral size))
    send ip port packet size _ = do
        to <- peekFixedBytes ip
        BS.packCStringLen (castPtr packet, fromIntegral size) >>= machineSend callbacks to (Port port)
    open stream ip port _ = peekFixedBytes ip >>= \to -> machineOpen callbacks stream to (Port port)
    write stream bytes size _ = BS.packCStringLen (castPtr bytes, fromIntegral size) >>= machineWrite callbacks stream
    close stream _ = machineClose callbacks stream

-- | Set the time for the next iteration.
toxMachineSetTime :: Machine -> Word64 -> IO ()
toxMachineSetTime (Machine machine) = Raw.tox_machine_set_time machine

-- | A UDP packet arrived from this address.
toxMachineReceive :: Machine -> MachineIp -> Port -> ByteString -> IO ()
toxMachineReceive (Machine machine) ip (Port port) packet =
    withFixedBytes ip $ \ipPtr -> withBytesLen packet $ \ptr size ->
        void (Raw.tox_machine_receive machine ipPtr port ptr size)

-- | Somebody opened a TCP stream to the machine. Return its number, or 0 if the
-- machine can't take it.
toxMachineAccept :: Machine -> IO Word32
toxMachineAccept (Machine machine) = Raw.tox_machine_accept machine

toxMachineRead :: Machine -> Word32 -> ByteString -> IO ()
toxMachineRead (Machine machine) stream bytes =
    withBytesLen bytes $ \ptr size -> void (Raw.tox_machine_read machine stream ptr size)

toxMachineClosed :: Machine -> Word32 -> IO ()
toxMachineClosed (Machine machine) = Raw.tox_machine_closed machine
